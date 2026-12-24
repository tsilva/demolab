"""Assemble, identify absolute relocations by linking at two bases, then emit a Chip RAM executable."""

import argparse, os, subprocess, sys
from pathlib import Path
from struct import pack

os.chdir(Path(__file__).resolve().parent)
P = os.getenv("CROSS", "m68k-elf-")


def run(t, *args):
    subprocess.run([P + t, *args], check=True)


parser = argparse.ArgumentParser(description=__doc__)
editions = parser.add_mutually_exclusive_group()
editions.add_argument(
    "--compact", action="store_true", help="build RIFT64 with the compressed soundtrack"
)
editions.add_argument(
    "--fast",
    action="store_true",
    help="build RIFT64-Fast with streamed music and a direct floppy loader",
)
editions.add_argument(
    "--silent", action="store_true", help="omit the music and decoder"
)
parser.add_argument(
    "--disk", action="store_true", help="also build a bootable floppy with xdftool"
)
args = parser.parse_args()
silent = args.silent
if args.fast:
    from fast.pack import install_boot, packed

    args.compact = True
name = (
    "RIFT64-Fast"
    if args.fast
    else "RIFT64" if args.compact else "RIFT-Silent" if silent else "RIFT"
)
if args.compact:
    for asset, expected in {
        "base": 384,
        "colors": 465,
        "detail": 3848,
        "fix": 426 if args.fast else 423,
        "rects": 23207,
        "tape": 26803,
        "vol": 64,
    }.items():
        folder = "fast" if args.fast and asset == "fix" else "compact"
        path = Path(folder) / (asset + ".bin")
        if path.stat().st_size != expected:
            raise ValueError(f"Unexpected size of {path}")
if not args.compact and not silent and Path("pulse.bin").stat().st_size != 201600:
    raise ValueError("Unexpected audio stream length")
subprocess.run([sys.executable, "tables.py"], check=True)
run(
    "as",
    *(["--defsym", "SILENT=1"] if silent else []),
    *(["--defsym", "COMPACT=1"] if args.compact else []),
    *(["--defsym", "FAST=1"] if args.fast else []),
    "-m68020",
    "--register-prefix-optional",
    "-o",
    "show.o",
    "show.s",
)


def link(base):
    run("ld", "-Ttext", hex(base), "-e", "start", "-o", "show.elf", "show.o")
    run("objcopy", "-O", "binary", "-j", ".text", "show.elf", "show.raw")
    return Path("show.raw").read_bytes()


data = link(0)
base = 0x12340000
other = link(base)
symbols = {
    s[2]: int(s[0], 16)
    for l in subprocess.check_output([P + "nm", "show.elf"], text=True).splitlines()
    if len(s := l.split()) == 3
}


def longs(*v):
    return pack(">" + len(v) * "I", *v)


i = 0
reloc = []
while i < len(data):
    if (
        i + 4 <= len(data)
        and int.from_bytes(other[i : i + 4], "big")
        - int.from_bytes(data[i : i + 4], "big")
        == base
    ):
        assert i % 2 == 0
        reloc.append(i)
        i += 4
    else:
        assert data[i] == other[i]
        i += 1
data += bytes(-len(data) % 4)
size = len(data) // 4
alloc = size + (symbols["extra"] + 3) // 4
if args.compact:
    # A floppy boot can leave less than a megabyte in the largest free
    # block. Put the decoder workspace and audio in a separate BSS hunk.
    boundary = symbols["ring"] - base
    assert boundary % 4 == 0 and size * 4 <= boundary < alloc * 4
    first = boundary // 4
    second = alloc - first
    groups = [[], []]
    data = bytearray(data)
    for offset in reloc:
        address = int.from_bytes(data[offset : offset + 4], "big")
        dest = int(address >= boundary)
        if dest:
            data[offset : offset + 4] = longs(address - boundary)
        groups[dest].append(offset)
    if args.fast:
        # Keep the loader and its input below the expanded program.
        prefix = (symbols["vectors"] - base) & ~3
        data, groups = packed(data, groups, prefix, run)
        size = len(data) // 4
        first += 16384 // 4
        alloc += 16384 // 4
    out = (
        longs(1011, 0, 2, 0, 1, first | 0x40000000, second | 0x40000000, 1001, size)
        + data
    )
    out += longs(
        1004, len(groups[0]), 0, *groups[0], len(groups[1]), 1, *groups[1], 0, 1010
    )
    out += longs(1003, second, 1010)
else:
    out = longs(1011, 0, 1, 0, 0, alloc | 0x40000000, 1001, size) + data
    if reloc:
        out += longs(1004, len(reloc), 0, *reloc, 0)
    out += longs(1010)
print(
    f"{name}   {len(out):,} bytes   {len(reloc)} relocations   {alloc * 4:,} bytes Chip RAM"
)
if args.compact and len(out) >= 64000:
    raise SystemExit("RIFT64 must fit below 64,000 bytes including the Hunk header")
Path(name).write_bytes(out)
if args.disk:
    run("as", "--register-prefix-optional", "-m68000", "-o", "boot.o", "boot.s")
    run("objcopy", "-O", "binary", "-j", ".text", "boot.o", "boot.bin")
    disk = name + ".adf"
    message = (
        "RIFT64  /  Preparing graphics and music. Allow about a minute."
        if args.compact
        else "RIFT   /   AMIGA 1200   /   Loading..."
    )
    Path("startup-sequence").write_text(
        (
            'Echo "RIFT64 finished"\n'
            if args.fast
            else f'Echo "{message}"\n' f'SYS:{name}\nEcho "RIFT finished"\n'
        ),
        encoding="ascii",
    )
    subprocess.run(
        [
            "xdftool",
            "-f",
            disk,
            "format",
            "Rift",
            "DOS1" if args.fast else "DOS0",
            "+",
            "makedir",
            "S",
            "+",
            "write",
            "startup-sequence",
            "S",
            "+",
            "write",
            name,
            "+",
            "boot",
            "write",
            "boot.bin",
        ],
        check=True,
    )
    if args.fast:
        install_boot(disk, name, out, run)
    if Path(disk).stat().st_size != 901120:
        raise ValueError("Expected a double-density ADF")
