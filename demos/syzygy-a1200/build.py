"""Assemble, identify absolute relocations by linking at two bases, then emit one Chip RAM hunk."""

import os, subprocess
from pathlib import Path
from struct import pack

os.chdir(Path(__file__).resolve().parent)
P = os.getenv("CROSS", "m68k-elf-")


def run(t, *args):
    subprocess.run([P + t, *args], check=True)


run("as", "-m68020", "--register-prefix-optional", "-o", "show.o", "show.s")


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
out = longs(1011, 0, 1, 0, 0, alloc | 0x40000000, 1001, size) + data
if reloc:
    out += longs(1004, len(reloc), 0, *reloc, 0)
out += longs(1010)
print(
    f"Syzygy   {len(out):,} bytes   {len(reloc)} relocations   {alloc * 4:,} bytes Chip RAM"
)
if len(out) > 65536:
    raise SystemExit("Executable exceeds 65536 bytes")
Path("Syzygy").write_bytes(out)
