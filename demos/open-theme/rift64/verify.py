"""Check PUAE capture from check.c, including the timeline and audio."""

import argparse
import array
import hashlib
from pathlib import Path
import re

# SHA-256 of concatenated, uncropped RGB24 frames from the original RIFT floppy.
REFERENCE = "07e402929cfda922ffece70b354d7b2bc05a0a7b8e4fdfedc7784d6be8e2bd37"


# 1,313 decoded blocks of 256 signed mono samples in the released RIFT64.
PAULA = "f71c532dca38d1deb6dde3871229734056d8aca6fd9264f8b27745721686e450"


def check_pixels(video, start, fps=None, limit=30):
    stride = 360 * 287 * 3
    digest = hashlib.sha256()
    first_visible = None
    with video.open("rb") as f:
        f.seek(start * stride)
        for tick in range(2150):
            frame = f.read(stride)
            if len(frame) != stride:
                raise ValueError(f"Truncated RGB24 frame at tick {tick}")
            if first_visible is None and any(frame):
                first_visible = start + tick
            digest.update(frame)
    if digest.hexdigest() != REFERENCE:
        raise ValueError(f"Video differs from RIFT. Got {digest.hexdigest()}")
    print("All 2150 frames match RIFT", REFERENCE)
    if fps is not None:
        print(
            f"Tick zero at {start / fps:.3f}s, first visible frame at {first_visible / fps:.3f}s"
        )
        if first_visible / fps >= limit:
            raise ValueError(f"Cold boot took at least {limit} seconds")


def verify(
    folder, silent=False, click=None, video=None, fast=False, turbo=False, warp=False
):
    log = (folder / "log").read_text(errors="replace")
    for option in (
        "CPU=68020, FPU=0",
        "24-bit",
        "RAM size 2097152",
        "chipset=aga",
        "cpu_cycle_exact=true",
        "fastmem_size=0",
        "JIT=0",
        "PAL mode",
    ):
        assert option in log, option
    assert not re.search(
        "illegal instruction|bus error at|address error at|software failure|DMA wait hack",
        log,
        re.I,
    )
    data = folder / "test"
    trace = [
        tuple(map(int, row.split()))
        for row in (data / "trace").read_text().splitlines()
    ]
    frames = [row for row in trace if row[1] < 2150]
    assert frames and frames[0][1] == 0, "No start tick"
    start = frames[0][0]
    last = frames[-1][1]
    assert all(
        f == start + i and tick == i
        for i, (f, tick, *_) in enumerate(frames[: last + 1])
    )
    if click is not None:
        assert 0 < last < 2149 and abs(start + last - click) < 5
        print("Mouse exit at tick", last)
        return
    assert last == 2149 and frames[-1][2] == 2150
    sounds = array.array("h")
    with (data / "audio.s16").open("rb") as f:
        f.seek(frames[0][3] * 4)
        sounds.frombytes(f.read((frames[2149][3] - frames[0][3]) * 4))
    peak = max(abs(min(sounds)), abs(max(sounds)))
    if silent:
        assert peak == 0, peak
    else:
        assert 1000 < peak < 32767 and max(map(abs, sounds[-20000:])) < 200
    print("All 2150 PAL ticks, peak PCM", peak)
    fps = None
    if fast or turbo or warp:
        fps = float(re.search(r"^AV ([0-9.]+)", log, re.M)[1])
        pcm = (data / "paula.raw").read_bytes()
        if hashlib.sha256(pcm).hexdigest() != PAULA:
            raise ValueError("Upcoming Paula samples differ from RIFT64")
        print("All 336128 music samples match RIFT64", PAULA)
    if video:
        check_pixels(video, start, fps, 10 if warp else 20 if turbo else 30)
        return
    for begin, end in (
        (0, 320),
        (320, 642),
        (642, 962),
        (962, 1282),
        (1282, 1602),
        (1602, 1842),
        (1946, 2150),
    ):
        samples = {
            hashlib.sha256(p.read_bytes()).digest()
            for p in data.glob("f*.ppm")
            if begin <= int(p.stem[1:]) - start < end
        }
        assert len(samples) >= 3, (begin, len(samples))
    print("Motion samples passed. Inspect the final PPM for the return to AmigaDOS.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, nargs="?", default=Path("."))
    parser.add_argument("--silent", action="store_true")
    check = parser.add_mutually_exclusive_group()
    check.add_argument("--click", type=int)
    check.add_argument(
        "--video", type=Path, help="check the full 360x287 RGB24 capture"
    )
    edition = parser.add_mutually_exclusive_group()
    edition.add_argument(
        "--warp",
        action="store_true",
        help="require a sub-10-second cold boot and check Paula data from FAST_PCM=1",
    )
    edition.add_argument(
        "--turbo",
        action="store_true",
        help="require a sub-20-second cold boot and check Paula data from FAST_PCM=1",
    )
    edition.add_argument(
        "--fast",
        action="store_true",
        help="check cold boot and Paula data from FAST_PCM=1",
    )
    args = parser.parse_args()
    if (args.fast or args.turbo or args.warp) and (args.silent or not args.video):
        parser.error("--fast, --turbo and --warp require a music build and --video")
    verify(
        args.folder,
        args.silent,
        args.click,
        args.video,
        args.fast,
        args.turbo,
        args.warp,
    )
