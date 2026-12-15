"""TIDAL / 96 bars in D minor. Generate signed Paula sample loops and four tracker lanes."""

import math, random, struct, os
from math import sin, pi, exp
from pathlib import Path

os.chdir(Path(__file__).resolve().parent)
rng = random.Random(801)
T = 2 * pi
samples = bytearray()


def synth(n, f):
    for i in range(n):
        samples.append(max(-127, min(127, round(124 * f(i / n)))) & 255)


def noise():
    return rng.uniform(-1, 1)


synth(
    2304,
    lambda t: (
        (
            sin(T * (8 * t + 2.35 * (1 - exp(-t * 32)))) * 0.98
            + noise() * 0.18 * exp(-t * 90)
        )
        * exp(-t * 3.9)
    ),
)
synth(
    1536,
    lambda t: (
        (
            noise() * 0.9
            + sin(T * (22 * t + 0.8 * (1 - exp(-t * 19)))) * 0.65 * exp(-t * 6)
        )
        * exp(-t * 4.4)
    ),
)
synth(
    640,
    lambda t: (
        (0.7 * noise() + 0.14 * sin(219 * T * t) + 0.14 * sin(157 * T * t))
        * exp(-t * 5)
    ),
)
synth(
    128,
    lambda t: (
        0.66 * sin(T * t)
        + 0.25 * sin(2 * T * t)
        + 0.17 * sin(3 * T * t)
        + 0.08 * sin(4 * T * t)
        + 0.09 * sin(6 * T * t)
    ),
)
for third in [19, 20, 21]:
    synth(
        1024,
        lambda t: sum(
            0.16 * sin(T * t * k)
            + 0.098 * sin(T * t * 2 * k)
            + 0.06 * sin(T * t * 3 * k)
            for k in [16, third, 24]
        ),
    )
synth(
    64,
    lambda t: (
        0.64 * sin(T * t)
        + 0.14 * sin(T * t * 2)
        + 0.18 * sin(T * t * 3)
        + 0.09 * sin(T * t * 5)
        + 0.07 * sin(T * t * 7)
    ),
)
synth(
    64,
    lambda t: (
        0.52 * sin(T * t)
        + 0.33 * sin(T * t * 2)
        + 0.16 * sin(T * t * 4)
        + 0.12 * sin(T * t * 6)
    ),
)
Path("samples.bin").write_bytes(samples)
# sample cycles run at 64 base, 128 bass and 1024 / 16 for three harmony loops
Path("periods.bin").write_bytes(
    struct.pack(
        ">64H",
        *[round(3546895 / (64 * 65.406 * 2 ** ((i - 2) / 12))) for i in range(64)],
    )
)
M = 64
S = 128
Dm = (2, 0)
Bb = (-2, M)
F = (5, M)
C = (0, M)
G = (7, 0)
A = (9, M)
Bs = (10, M)
seqs = [
    [Dm, Bb, F, C, Dm, Bb, G, C],
    [Dm, Dm, Bb, C, Dm, F, Bb, C],
    [Bb, C, Dm, F, Bb, G, Dm, C],
    [G, Bb, Dm, C, G, Bb, C, A],
    [Dm, F, Bb, G, Dm, C, Bb, C],
    [Bb, Bb, Dm, Dm, G, G, C, A],
    [Dm, C, Bb, C, Dm, C, G, A],
    [Dm, Bb, F, C, Dm, Bb, G, C],
    [Bb, C, Dm, Dm, G, Bb, C, A],
    [Dm, Dm, Bb, C, Dm, F, Bb, C],
    [Bb, C, Dm, F, Bb, C, G, A],
    [Dm, Bb, F, C, G, A, Dm, Dm],
]
grooves = [
    "................",
    "K...S...K...S...",
    "K.h.S.h.K.K.S.h.",
    "K.h.S.h.KhK.S.h.",
    "K.h.K.h.K.h.K.h.",
    "................",
    "K.h.S.h.K.K.S.hh",
    "K.h.K.h.K.h.K.h.",
    "K..hS.h..KK.S.hh",
    "K.h.K.h.K.h.K.h.",
    "K.h.S.h.KhK.S.hK",
    "K...S...K...S...",
]
score = bytearray()
for part, seq in enumerate(seqs):
    for bar, (root, mode) in enumerate(seq):
        tri = [0, 3 if mode == 0 else 4, 7, 12, 15 if mode == 0 else 16, 19]
        for step in range(16):
            d = " .KSh".index(grooves[part][step])
            d = max(0, d - 1)
            if part not in [0, 5, 11] and bar == 7 and step >= 12:
                d = [2, 2, 3, 2][step - 12]
            if part in [0, 5] and bar >= 4 and step in [2, 6, 10, 14]:
                d = 3
            b = 0
            l = 0
            pad = 0
            r = root + 2
            if r < 2:
                r += 12
            if step == 0:
                pad = (r + 12) | mode
            if step == 10 and part in [2, 4, 8, 10]:
                pad = (r + 12) | S
            if part in [0, 5, 11]:
                if step == 0:
                    b = r
                if step in [0, 3, 6, 10, 14] and (bar > 0 or part):
                    l = r + 12 + tri[[5, 4, 3, 2, 1][[0, 3, 6, 10, 14].index(step)]]
            else:
                if step in [0, 3, 6, 8, 10, 14]:
                    b = r + {3: 12, 10: 7, 14: 12}.get(step, 0)
                if part in [1, 3, 6, 8, 10]:
                    if step in [0, 2, 3, 6, 8, 11, 14]:
                        l = (
                            r
                            + 12
                            + tri[[3, 2, 1, 2, 0, 2, 4, 3][(step + bar % 2) % 8]]
                            + (M if part in [3, 8] else 0)
                        )
                elif part in [2, 4, 7, 9]:
                    l = r + 12 + tri[[0, 2, 3, 4, 2, 1, 3, 2][(step + bar // 2) % 8]]
                    if part in [4, 9]:
                        l += M
            if part == 11 and bar >= 4:
                d = 0
            if part == 11 and bar == 7:
                b = l = pad = 0
            if (l & 63) > 35:
                l -= 12
            score.extend((d, b, pad, l))
assert len(score) == 6144
Path("score.bin").write_bytes(score)
