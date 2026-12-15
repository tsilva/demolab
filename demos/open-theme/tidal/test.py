"""Run an isolated PAL A1200 integration test with a supplied PUAE libretro core."""

import sys
import subprocess as sp
from pathlib import Path
import tempfile
import array
import shutil
import re
import hashlib

here = Path(__file__).resolve().parent


def run():
    if len(sys.argv) != 2:
        raise SystemExit("Usage: python3 test.py /path/to/puae_libretro.dylib")
    core = Path(sys.argv[1]).resolve(strict=True)
    demo = here / "TIDAL"
    assert 0 < demo.stat().st_size <= 65536
    with tempfile.TemporaryDirectory(prefix="tidal-", dir=here) as folder:
        root = Path(folder)
        disk = root / "disk"
        (disk / "s").mkdir(parents=True)
        dst = root / "test"
        dst.mkdir()
        shutil.copyfile(demo, disk / "TIDAL")
        (disk / "s/startup-sequence").write_text('TIDAL\necho "TIDAL EXITED"\n')
        cfg = root / "stock.uae"
        cfg.write_text(
            "chipset=aga\ncpu_model=68020\ncpu_24bit_addressing=true\ncpu_speed=real\nchipmem_size=4\nfastmem_size=0\nbogomem_size=0\n"
            + f'filesystem2=rw,DH0:DEMO:"{disk}",0\n'
        )
        exe = root / "harness"
        sp.run(["cc", "-O2", here / "check.c", "-o", exe, "-ldl"], check=True, cwd=root)
        for total, click in [(820, 575), (9800, -1)]:
            proc = sp.run(
                [exe, core, cfg, str(total), "50", str(click)],
                cwd=root,
                capture_output=True,
                timeout=300,
            )
            log = proc.stderr.decode(errors="replace")
            if proc.returncode:
                raise RuntimeError(log[-3000:])
            verify(dst, log, click)
            for name in [
                "log",
                "trace",
                "audio.s16",
                "f00800.ppm" if click > 0 else "f09750.ppm",
            ]:
                if name == "log":
                    (dst / name).write_text(log)
                shutil.copyfile(
                    dst / name, here / (("mouse-" if click > 0 else "full-") + name)
                )


def verify(dst, log, click):
    for text in [
        "CPU=68020",
        "RAM size 2097152",
        "chipset=aga",
        "cpu_cycle_exact=true",
        "24-bit",
    ]:
        assert text in log, text
    assert not re.search(
        "illegal instruction|bus error at|address error at|software failure|DMA wait hack",
        log,
        re.I,
    )
    raw = [
        tuple(map(int, line.split()))
        for line in (dst / "trace").read_text().splitlines()
    ]
    frames = [row for row in raw if row[1] < 9216]
    start = frames[0][0] - frames[0][1]
    end = next(row[0] for row in frames if row[1] == frames[-1][1])
    assert all(f - t == start for f, t, *rest in frames if f <= end)
    assert len([r for r in frames if r[0] <= end]) == end - frames[0][0] + 1
    if click > 0:
        assert abs(end - click) < 5
        print("Mouse exit after tick", frames[-1][1])
    else:
        assert frames[-1][1] == 9215 and raw[-1][2] == 9216
        print(
            "Frame counter advanced once per emulated frame from",
            frames[0][1],
            "to 9215",
        )
        snd = array.array("h")
        snd.frombytes((dst / "audio.s16").read_bytes())
        peak = max(abs(min(snd)), abs(max(snd)))
        assert 1000 < peak < 32767
        print("PCM peak", peak)
        for scene in range(12):
            values = set()
            for f in range(start + scene * 768 + 100, start + scene * 768 + 600):
                if f % 50 == 0:
                    values.add(
                        hashlib.sha256((dst / f"f{f:05}.ppm").read_bytes()).digest()
                    )
            assert len(values) > 5
        print(
            "Motion detected in all 12 parts. Inspect the final PPM for the shell message."
        )


if __name__ == "__main__":
    run()
