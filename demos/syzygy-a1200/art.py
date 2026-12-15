"""Palette, projection and texture compiler. Input is a small set of shader layers."""

import math, struct
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from pack import pack
from math import *

R = np.random.default_rng(128)


def rgb(a):
    return Image.fromarray(np.uint8(np.clip(a, 0, 255)))


def res(a, w=128, h=64):
    return np.array(rgb(a).resize((w, h), Image.Resampling.LANCZOS))


def quant(images, n):
    big = rgb(
        np.concatenate([a.reshape(-1, 3) for a in images]).reshape(-1, 128, 3)
    ).quantize(n, method=0, dither=0)
    pal = np.array(big.getpalette()[: n * 3]).reshape(-1, 3)
    pal = np.pad(pal, ((0, n - len(pal)), (0, 0)))
    idx = np.array(big).flatten()
    results = []
    for a in images:
        count = a.shape[0] * a.shape[1]
        results.append(idx[:count].reshape(a.shape[:2]))
        idx = idx[count:]
    return results, pal


def savepal(n, p):
    full[n] = np.clip(np.rint(p), 0, 255).astype(int)
    p = np.clip(np.rint(p / 17), 0, 15).astype("int32")
    assert p.shape == (64, 3), p.shape
    pals[n] = p[:, 0] * 256 + p[:, 1] * 16 + p[:, 2]


def store(name, a):
    global raw
    defs.append(f".equ {name},assets+{len(raw)}")
    raw.extend(a.tobytes())
    print(name, a.shape, len(pack(a.tobytes())))
    if len(raw) % 2:
        raw.append(0)


raw = bytearray()
defs = []
pals = {}
full = {}
# Middle-format shader stills are stored as lossless RGB in the source kit.
sky, land, sea, orb, flower, city, gem = np.split(
    np.array(Image.open("layers.png")), 7, axis=0
)
sky = res(sky[:, 192:576], 112, 112)
sky = np.pad(sky, ((0, 0), (8, 8), (0, 0)), mode="reflect")
# Rebuild the thin superheated photosphere after minification.
Y, X = np.mgrid[0:112, 0:128]
rr = np.hypot(X - 63.5, Y - 55.5)
sky[rr < 16.2] = [20, 10, 14]
sky[(rr >= 16.2) & (rr < 17.3)] = [255, 250, 215]
land = res(land)
sea = res(sea)[38:]
sea = np.pad(sea, ((0, 6), (0, 0), (0, 0)), mode="reflect")
(qsky, ql, qw), p = quant([sky, land, sea], 31)
ql = ql + 1
ql[land.max(2) < 62] = 0
qsky += 1
qw += 1
# Reserve a white-hot pixel for the photosphere.
qsky[(rr >= 16.2) & (rr < 17.3)] = 32

pal = np.vstack(([103, 57, 38], p))
savepal(0, np.vstack((pal, np.tile([255, 244, 226], (32, 1)))))
savepal(7, np.vstack((pal, np.tile([255, 244, 226], (32, 1)))))
store("sky", qsky)
store("mountains", ql)
store("water", qw)
# A monochrome drawing of the original six stroked letters.
im = Image.new("1", (256, 12))
d = ImageDraw.Draw(im)
for i, ch in enumerate("SYZYGY"):
    x = 83 + 18 * i
    if ch == "Y":
        d.line((x, 0, x + 5, 5, x + 10, 0), 1)
        d.line((x + 5, 5, x + 5, 11), 1)
    if ch == "Z":
        d.line((x, 0, x + 10, 0, x, 11, x + 10, 11), 1)
    if ch == "G":
        d.arc((x, 0, x + 11, 11), 0, 270, 1)
        d.line((x + 6, 5, x + 11, 5), 1)
    if ch == "S":
        d.line(
            (
                x + 10,
                0,
                x + 3,
                0,
                x,
                2,
                x,
                4,
                x + 2,
                5,
                x + 8,
                5,
                x + 10,
                7,
                x + 10,
                9,
                x + 7,
                11,
                x,
                11,
            ),
            1,
        )
logo = np.array(im)
store("letters", np.packbits(logo, axis=1))
outline = np.zeros((14, 256), dtype=bool)
for dy in [0, 1, 2]:
    for dx in [-1, 0, 1]:
        outline[dy : dy + 12] |= np.roll(logo, dx, axis=1)
store("outline", np.packbits(~outline, axis=1))
for k, frame, name, inks in [
    (1, orb, "starlight", [[201, 137, 86], [141, 219, 255], [255, 245, 206]]),
    (4, flower, "nebula", [[172, 87, 194], [234, 119, 183], [255, 206, 201]]),
]:
    # Reduce the nebula to a four-plane field. Keep the two high planes for geometry.
    a = res(frame)
    if k == 1:
        yy, xx = np.mgrid[:64, :128]
        radius = np.hypot(xx - 55.4, yy - 35.2)
        a[radius < 8] = [131, 243, 255]
        a[(radius >= 7.4) & (radius < 8.4)] = [244, 255, 255]
    (q,), p = quant([a], 16)
    g = np.vstack((p, *[np.clip(np.array(c) + p * 0.21, 0, 255) for c in inks]))
    savepal(k, g)
    store(name, q)
# Periodic log-depth atlas. Warp the ring radius per sector to recover straight edges.
y, x = np.mgrid[:64, :128]
a = x * 2 * pi / 128


def sector(n):
    return (a + pi / n) % (2 * pi / n) - pi / n


def bell(d, w):
    return np.exp(-abs(d) / w)


z = y + np.log(np.cos(sector(6))) * 46
u = (z + 8) % 16 - 8
c = lambda h: np.array(h)[None, None, :]
f = lambda v: v[:, :, None]
lit = np.cos(a * 36 + 0.12) > 0
base = 0.11 + 0.42 * bell(u, 3) + 0.19 * lit + 0.23 * np.cos(a * 36) ** 16
heat = np.floor((z + 8) / 16) % 4 == 2
hue = np.where(f(heat), c([255, 121, 50]), c([43, 169, 244]))
v = (
    hue * f(base + bell(u, 0.98) * 1.45 + bell(u + 3, 0.52) * lit * 1.1)
    + f(bell(u, 0.73)) * c([218, 232, 248])
    + f(np.cos(3 * a) ** 48) * c([35, 28, 21])
    + c([19, 16, 30])
)
(q,), p = quant([np.uint8(v.clip(0, 255))], 64)
store("neon", q)
savepal(2, p)
# Tiled faces of a Menger corridor.
z = y + np.log(np.cos(sector(4))) * 46
u = np.tan(sector(4)) * 0.5 + 0.5
v = (z / 32) % 1
m = 0.71 + 0.20 * np.cos(a * 2) + 0.09 * np.sin(2 * pi * v)
m -= 0.21 * (v > 0.83)
m += 0.18 * bell(v - 0.83, 0.045)
m -= 0.20 * bell(abs(u - 0.5) - 0.49, 0.045)
for j in range(2):
    s = 3**j
    X = (u * s) % 1
    Y = (v * s) % 1
    hole = (abs(X - 0.5) < 1 / 6) & (abs(Y - 0.5) < 1 / 6)
    m = np.where(hole, m * (0.14 + 0.12 * j), m)
    m += 0.21 * bell(np.maximum(abs(X - 0.5), abs(Y - 0.5)) - 1 / 6, 0.017)
m += 0.165 * (np.abs(np.cos(u * 9 * pi) * np.cos(v * 9 * pi)) > 0.78)
m = np.round(m * 14) / 14
q = np.clip(m * 45, 0, 63).astype("uint8")
store("sponge", q)
savepal(
    3,
    np.array(
        [
            np.interp(np.arange(64), [0, 17, 39, 63], v)
            for v in [(35, 91, 215, 255), (30, 72, 187, 248), (55, 114, 165, 235)]
        ]
    ).T,
)
# A rolling city viewed through a square texture, with a second, closer street.
a = res(city, 128, 128)
a = np.clip((a.astype(float) - 64) * 1.32 + 64, 0, 255).astype("uint8")
(q,), p = quant([a], 48)
p = np.vstack(
    (
        p,
        [
            [69, 14, 42],
            [104, 19, 50],
            [136, 17, 51],
            [167, 25, 61],
            [204, 30, 84],
            [237, 61, 97],
            [222, 83, 100],
            [255, 161, 128],
            [29, 21, 56],
            [39, 34, 72],
            [45, 61, 111],
            [56, 94, 136],
            [86, 150, 180],
            [139, 204, 217],
            [113, 161, 216],
            [245, 195, 121],
        ],
    )
)
store("skyline", q)
savepal(5, p)
# Ship the radial lookup in one quadrant, delta encoded by columns.
Y, X = np.mgrid[0:44, 0:80] + 0.5
uv = np.stack(
    (
        np.rint(46 * np.log(np.sqrt(X * X + Y * Y))),
        np.rint(np.arctan2(Y, X) * 128 / pi),
    ),
    axis=-1,
).astype("uint8")
delta = uv.copy()
delta[:, 1:] -= uv[:, :-1]
store("quadrant", delta)
# Crystal body. Surface longitude is sampled live on the Amiga.
back = res(gem)
Y, X = np.mgrid[:64, :128]
r = np.hypot(X - 63.5, Y - 31.5)
grad = np.exp(-np.maximum(0, r - 24)[:, :, None] / 10)
back = np.where((r < 25.5)[:, :, None], np.array([35, 195, 185]) * grad, back).astype(
    "uint8"
)
cr = res(gem[59:325, 251:517], 64, 64)
cr = np.clip((cr.astype(float) - 91) * 1.58 + 91, 0, 255).astype("uint8")
tex = np.concatenate([cr, cr[:, ::-1]], axis=1)
(qb, qt), p = quant([back, tex], 64)
store("halo", qb)
store("surface", qt[:, :64])
savepal(6, p)
yy, xx = np.mgrid[:52, :52] - 25.5
r = np.hypot(xx, yy)
th = np.arctan2(yy, xx)
rad = 25.2 + 1.1 * np.cos(8 * th) + 0.3 * np.sin(15 * th)
lon = (
    np.arcsin(np.clip(xx / np.sqrt(np.maximum(1, rad * rad - yy * yy)), -1, 1)) * 20
    + 32
)
lat = np.arcsin(np.clip(yy / 26, -1, 1)) * 20 + 32
mapping = np.where(r <= rad, (np.uint16(lat) * 128 + np.uint16(lon)), 65535).astype(
    ">u2"
)
store("body", mapping)
# Palette alternatives for the blue temple and the final zoom of the crystal.
for k in [3, 6]:
    u = pals[k]
    if k == 3:
        pals[8] = (
            np.minimum(15, (u & 15) * 0.85).astype(int) * 256
            + np.minimum(15, ((u >> 4) & 15) * 1.14).astype(int) * 16
            + (u >> 8)
        )
    else:
        pals[9] = (u & 0xFF0) + np.minimum(15, (u & 15) * 1.32).astype(int)
full[8] = np.minimum(full[3][:, ::-1] * [0.74, 1.08, 1.24], 255).astype(int)
full[9] = np.minimum(full[6] * [1.0, 0.92, 1.35], 255).astype(int)


def ink(arr):
    return arr[:, 0] * 256 + arr[:, 1] * 16 + arr[:, 2]


Path("pal.bin").write_bytes(
    np.array(
        [ink(full[i] >> 4) for i in range(10)] + [ink(full[i] & 15) for i in range(10)],
        dtype=">u2",
    ).tobytes()
)
from assetpack import compress

Path("assets.bin").write_bytes(compress(bytes(raw)))
Path("offsets.inc").write_text("\n".join(defs) + f"\n.equ TOTAL,{len(raw)}\n")
print("art", len(raw), len(pack(bytes(raw))))
