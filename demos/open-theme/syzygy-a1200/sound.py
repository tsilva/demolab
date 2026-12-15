"""The 256-beat Syzygy score reduced to four Paula lanes."""

import numpy as np
from math import *
from pathlib import Path
import struct
from pack import pack

rng = np.random.default_rng(417)
H = [
    [38, 53, 57, 60, 64],
    [34, 53, 57, 62, 65],
    [41, 53, 57, 60, 67],
    [36, 52, 55, 60, 62],
    [31, 50, 53, 58, 62],
    [33, 52, 55, 57, 61],
]
form = [
    0,
    1,
    2,
    3,
    1,
    4,
    0,
    3,
    0,
    1,
    2,
    3,
    1,
    4,
    0,
    5,
    1,
    2,
    0,
    3,
    4,
    1,
    0,
    5,
    0,
    1,
    2,
    3,
    1,
    3,
    0,
    0,
]
arp = [1, 3, 2, 4, 2, 3, 1, 2, 1, 3, 4, 2, 3, 2, 4, 3]
phrase = [
    [81, 79, 77, 76, 74, 72],
    [77, 76, 74, 72, 69, 72],
    [81, 84, 86, 84, 81, 79],
    [79, 76, 72, 74, 76, 79],
]
pos = [0, 12, 16, 28, 40, 52, 64]


def drums(b):
    return 48 <= b < 62 or 64 <= b < 126 or 160 <= b < 223


def hz(m):
    return 440 * 2 ** ((m - 69) / 12)


wave = lambda x: np.sin(2 * pi * x)
saw = lambda x: 2 * (x % 1) - 1
data = bytearray()
notes = [bytes(10)]


def sample(w):
    a = len(data)
    data.extend(np.clip(np.round(125 * w), -127, 127).astype(np.int8).tobytes())
    assert len(w) % 2 == 0
    return a, len(w) // 2


def note(s, period, volume, mode=0, duration=0):
    cmd = struct.pack(">HHHBBH", *s, round(period), volume, mode, duration)
    assert 124 <= period < 65535
    if cmd not in notes:
        notes.append(cmd)
    return notes.index(cmd)


t = np.arange(1728) / 8250
kick = np.clip(
    wave(49 * t + 2.6 * (1 - np.exp(-65 * t)) + 0.24 * (1 - np.exp(-520 * t))) * 1.32,
    -1,
    1,
) * np.exp(-7 * t)
noise = rng.uniform(-1, 1, len(t))
snare = wave(176 * t + 0.55 * (1 - np.exp(-190 * t))) * np.exp(-29 * t) + noise * (
    0.56 + 0.3 * wave(73 * t) * np.clip(1 - 26 * t, 0, 1)
) * np.exp(-13 * t)
K = sample(kick)
KS = sample(0.72 * kick + 0.64 * snare)
SN = sample(snare[:896])
HH = sample((np.diff(noise)[:640] * 0.8) * np.exp(-48 * t[:640]))
boom = note(K, 430, 54)
crack = note(KS, 430, 56)
hat = note(HH, 294, 24)
soft = note(K, 430, 41)
t = np.arange(128) / 128
bass = sample(0.67 * wave(t) + 0.36 * (saw(t) + 0.3 * saw(2 * t)))
t = np.arange(32) / 32
glass = sample(
    0.75 * wave(t + 0.146 * wave(2 * t)) + 0.16 * wave(4 * t) + 0.18 * wave(t)
)
lead = sample(0.62 * saw(t) + 0.26 * saw(2 * t) + 0.55 * wave(t))
# Dense detuned chord loops. Each spans 1/8 second.
pads = []
t = np.arange(1024) / 1024
for c in H:
    a = np.zeros_like(t)
    for k in c[1:]:
        n = round(hz(k) / 8)
        a += (
            0.68 * wave(n * t)
            + 0.19 * wave((n + 1) * t)
            + 0.24 * saw(2 * n * t)
            + 0.39 * saw(round(n / 2) * t)
        )
    a = np.fft.irfft(np.fft.rfft(a) * np.exp(-np.arange(513) / 180))
    pads.append(sample(np.tanh(a * 0.34)))
seq = np.zeros((2048, 4), dtype=np.uint8)
for j, ch in enumerate(form):
    part = j // 4
    b = j * 8
    c = H[ch]
    s = b * 8
    seq[s, 2] = note(pads[ch], 433, 38, 3)
    if not drums(b):
        seq[s, 1] = note(bass, 3546895 / 128 / hz(c[0]), 32, 3)
    for i in range(8):
        k = b + i
        r = k * 8
        if drums(k):
            seq[r, 0] = crack if k % 2 else boom
            seq[r + 4, 0] = hat
            if part >= 3:
                seq[r + 6, 0] = note(HH, 276, 12)
            for z in [1, 2, 3]:
                seq[r + z * 2, 1] = note(
                    bass,
                    3546895 / 128 / hz(c[0] + 12 * (z == 3 and i % 2)),
                    54 if z == 2 else 43,
                    1,
                )
        elif part in [1, 4] and not i % 2:
            seq[r, 0] = soft
        if 16 <= k < 248:
            count = 4 if part in [2, 3, 6] else 2
            for a in range(count):
                idx = (i * count + a) % 16
                if part in [7, 0, 4] and idx % 3:
                    continue
                key = c[arp[idx]] + 12 + 12 * (idx == 6)
                if key > 81:
                    key -= 12
                seq[r + a * 8 // count, 3] = note(
                    glass, 3546895 / 32 / hz(key), 23 if a else 32, 2
                )
    if part in [3, 4, 5, 6, 7]:
        for m, key in enumerate(phrase[j % 4]):
            if j % 4 == 3 and part in [3, 5] and key == 72:
                key = 73
            if j % 4 == 3 and part == 7:
                if m > 1:
                    continue
                key = 74 if m else 77
            p = s + pos[m]
            if part in [4, 7]:
                seq[p : p + 7, 3] = 0
                seq[p, 3] = note(glass, 3546895 / 32 / hz(key - 12), 40, 5)
            else:
                # Leave space for a glass pickup at the end of each lead note.
                seq[p : s + pos[m + 1] - 2, 3] = 0
                seq[p, 3] = note(lead, 3546895 / 32 / hz(key - 12), 34, 4)
    if part in [1, 2, 4, 5] and j % 4 == 3:
        for i in range(24):
            seq[s + 32 + (2 * i if i < 8 else i + 8), 0] = note(SN, 370, 9 + i * 2)
# Fit the quieter string and echo passages in the otherwise idle percussion lane.
for j, ch in enumerate(form):
    part = j // 4
    start = j * 64
    if part in [0, 7] or (part == 1 and j % 4 < 2) or part == 4:
        if part in [0, 7]:
            seq[start, 0] = note(pads[ch], 431, 23, 3)
        for n in range(start, start + 57):
            if seq[n, 3] and n + 6 < 248 * 8 and not seq[n + 6, 0]:
                v = seq[n, 3]
                period = struct.unpack(">H", notes[v][4:6])[0]
                seq[n + 6, 0] = note(glass, period, 12, 2)
assert len(notes) < 256
Path("instruments.bin").write_bytes(b"".join(notes) + data)
Path("music.inc").write_text(f".equ SAMPLEOFF,{len(notes) * 10}\n")
Path("song.bin").write_bytes(pack(seq.tobytes()))
print("Music", len(notes), len(data), len(pack(seq.tobytes())))
