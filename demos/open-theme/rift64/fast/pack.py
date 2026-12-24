"""Pack the fast variant and build a boot block for the final FFS layout."""

from pathlib import Path
from struct import pack, unpack, unpack_from
import subprocess


def compress(data):
    # Shortest parse for literal strings and 12-bit back references.
    size = len(data)
    cost = [0] * (size + 1)
    choices = [None] * size
    # Force a packet boundary in the live test marker.
    cut = data.index(b"RIFT2026") + 4
    for i in reversed(range(size)):
        remaining = (cut if i < cut else size) - i
        best = min(
            (1 + n + cost[i + n], n, 0) for n in range(1, min(127, remaining) + 1)
        )
        for n in range(3, min(10, remaining) + 1):
            j = data.rfind(data[i : i + n], max(0, i - 4095), i + n - 1)
            if j < 0:
                break
            best = min(best, (2 + cost[i + n], n, i - j))
        cost[i], *choices[i] = best
    out = bytearray()
    i = 0
    while i < size:
        n, dist = choices[i]
        if dist:
            out.extend(pack(">H", 0x8000 | ((n - 3) << 12) | dist))
        else:
            out.append(n)
            out.extend(data[i : i + n])
        i += n
    out.append(0)
    return out


def packed(data, groups, prefix, run, turbo=False, warp=False):
    tail = prefix
    if warp:
        from warp.pack import compress as compress_code, drum

        # The 520-byte dictionary ends the prefix. Its 3,328 indices
        # use a separate model, followed by the unmodified asset tail.
        stream = compress_code(data[:prefix]) + drum(data[prefix : prefix + 3328])
        tail += 3328
    else:
        stream = compress(data[:prefix])
    for group in groups:
        for index in group + [0]:
            stream.extend(pack(">H", index))
    Path("stream.bin").write_bytes(stream)
    run(
        "as",
        "-m68020",
        "--register-prefix-optional",
        "--defsym",
        f"PREFIX={prefix}",
        "--defsym",
        f"REST={len(data)-tail}",
        *(["--defsym", "TURBO=1"] if turbo else []),
        "-o",
        "loader.o",
        "warp/loader.s" if warp else "fast/loader.s",
    )
    run("objcopy", "-O", "binary", "-j", ".text", "loader.o", "loader.bin")
    stub = Path("loader.bin").read_bytes()
    assert len(stub) < 16384
    target = stub.index(pack(">II", 16384, 0))
    code = stub + data[tail:]
    assert b"RIFT2026" not in code
    return code, [[target], [target + 4]]


def install_boot(disk, name, executable, run, warp=False):
    from amitools.fs.ADFSVolume import ADFSVolume
    from amitools.fs.FSString import FSString
    from amitools.fs.blkdev.BlkDevFactory import BlkDevFactory

    if warp:
        # Keep the first seek short. Start the FFS free-space scan at
        # the boot tracks, then reopen the volume to verify the extents.
        dev = BlkDevFactory().open(disk)
        try:
            volume = ADFSVolume(dev)
            volume.open()
            try:
                volume.bitmap.find_start_off = 0
                volume.write_file(executable, FSString(name))
            finally:
                volume.close()
        finally:
            dev.close()

    dev = BlkDevFactory().open(disk, read_only=True)
    try:
        volume = ADFSVolume(dev)
        volume.open()
        blocks = volume.get_file_path_name(FSString(name)).data_blk_nums
        volume.close()
    finally:
        dev.close()

    spans = []
    for sector in blocks:
        offset = 512 * sector
        if spans and sum(spans[-1]) == offset:
            spans[-1][1] += 512
        else:
            spans.append([offset, 512])
    Path("spans.bin").write_bytes(b"".join(pack(">II", *x) for x in spans) + bytes(4))
    header = unpack_from(">9I", executable)
    first, second = (4 * (word & 0x3FFFFFFF) for word in header[5:7])
    words = len(executable) // 4
    checksum = sum(unpack(f">{words}I", executable)) & 0xFFFFFFFF
    run(
        "as",
        "-m68020",
        "--register-prefix-optional",
        "--defsym",
        f"MEMSIZE={first+second+64}",
        *(["--defsym", "WARP=1"] if warp else []),
        "--defsym",
        f"SIZE={4*header[8]}",
        "--defsym",
        f"BOUNDARY={first}",
        "--defsym",
        f"WORDS={words}",
        "--defsym",
        f"TOTAL={checksum}",
        "-o",
        "boot.o",
        "fast/boot.s",
    )
    run("objcopy", "-O", "binary", "-j", ".text", "boot.o", "boot.bin")
    subprocess.run(["xdftool", disk, "boot", "write", "boot.bin"], check=True)
    raw = Path(disk).read_bytes()
    loaded = b"".join(raw[start : start + length] for start, length in spans)
    if loaded[: len(executable)] != executable:
        raise ValueError("Boot extents differ from the executable")
