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
    demo = here / "Syzygy"
    assert 0 < demo.stat().st_size <= 65536
    with tempfile.TemporaryDirectory(prefix="syzygy-", dir=here) as folder:
        root = Path(folder)
        disk = root / "disk"
        (disk / "s").mkdir(parents=True)
        dst = root / "test"
        dst.mkdir()
        shutil.copyfile(demo, disk / "Syzygy")
        (disk / "s/startup-sequence").write_text('Syzygy\necho "SYZYGY EXITED"\n')
        cfg = root / "stock.uae"
        cfg.write_text(
            "chipset=aga\ncpu_model=68020\ncpu_24bit_addressing=true\ncpu_speed=real\nchipmem_size=4\nfastmem_size=0\nbogomem_size=0\n"
            + f'filesystem2=rw,DH0:DEMO:"{disk}",0\n'
        )
        exe = root / "harness"
        sp.run(["cc", "-O2", here / "check.c", "-o", exe, "-ldl"], check=True, cwd=root)
        for total, click in [(820, 575), (6510, -1)]:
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
                "f00800.ppm" if click > 0 else "f06500.ppm",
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
    frames = [row for row in raw if row[1] < 6000]
    start = frames[0][0] - frames[0][1]
    end = next(row[0] for row in frames if row[1] == frames[-1][1])
    # The host can sample the 68020 on either side of the VBlank service.
    assert all(abs((f - t) - start) <= 1 for f, t, *rest in frames if f <= end)
    assert len([r for r in frames if r[0] <= end]) == end - frames[0][0] + 1
    if click > 0:
        assert abs(end - click) < 5
        print("Mouse exit after tick", frames[-1][1])
    else:
        assert frames[-1][1] == 5999 and raw[-1][2] == 6000
        print("Completed 6,000 PAL ticks")
        for i in range(8):
            updates = len({r[4] for r in frames if r[4] // 750 == i})
            print(f"Part {i + 1}, {updates} rendered frames, {updates / 15:.1f} fps")
            assert 95 <= updates <= 750
        snd = array.array("h")
        snd.frombytes((dst / "audio.s16").read_bytes())
        peak = max(abs(min(snd)), abs(max(snd)))
        assert 1000 < peak < 32767
        print("PCM peak", peak)
        for scene in range(8):
            values = set()
            for f in range(start + scene * 750 + 100, start + scene * 750 + 600):
                if f % 50 == 0:
                    values.add(
                        hashlib.sha256((dst / f"f{f:05}.ppm").read_bytes()).digest()
                    )
            assert len(values) > 5
        print(
            "Motion detected in all eight parts. Inspect the final PPM for the shell message."
        )


if __name__ == "__main__":
    run()
