"""Fixed-point model vertices and radial seed vectors."""

import os, random, math, struct
from pathlib import Path
from math import sin, cos, pi

os.chdir(Path(__file__).resolve().parent)
rng = random.Random(137)
a = bytearray()
for n in range(160):
    t = rng.random() * pi * 2
    a.extend(struct.pack(">bb", round(127 * cos(t)), round(82 * sin(t))))
for shape in range(2):
    for n in range(288):
        t = 2 * pi * n / 288
        if shape == 0:
            x = 23 * (sin(t) + 2 * sin(2 * t))
            y = 23 * (cos(t) - 2 * cos(2 * t))
            z = 23 * (-sin(3 * t))
        else:
            v = 2 * pi * (n % 12) / 12
            u = 2 * pi * (n // 12) / 24
            x = (48 + 21 * cos(v)) * cos(u)
            y = (48 + 21 * cos(v)) * sin(u)
            z = 21 * sin(v)
        a.extend(struct.pack(">bbb", round(x), round(y), round(z)))
Path("shapes.bin").write_bytes(a)
