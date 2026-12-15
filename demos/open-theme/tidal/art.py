"""Generate the five base bitplanes of each scene. Palette indices are animated by the Copper."""

import math, random, struct, os
from pathlib import Path
from PIL import Image, ImageDraw
import numpy as np
from math import sin, cos, pi, sqrt

os.chdir(Path(__file__).resolve().parent)
rng = random.Random(44)
R = rng.randrange
X, Y = np.meshgrid(np.arange(320), np.arange(192))


def init():
    global im, p
    im = Image.new("L", (320, 192), 1)
    p = ImageDraw.Draw(im)


def poly(c, *v):
    p.polygon(v, c)


def box(c, x, y, u, v):
    p.rectangle((x, y, u, v), c)


def line(c, *v):
    p.line(v, c)


def disk(c, x, y, r):
    p.ellipse((x - r, y - r, x + r, y + r), c)


alphabet = dict(
    zip(
        "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-./:",
        [
            "699F999",
            "E99E99E",
            "7888887",
            "E99999E",
            "F88E88F",
            "F88E888",
            "788B997",
            "999F999",
            "7222227",
            "1111996",
            "9ACEA99",
            "888888F",
            "9FF9999",
            "9DDDBB9",
            "6999996",
            "E99E888",
            "69999B7",
            "E99EA99",
            "788611E",
            "F222222",
            "9999996",
            "9999966",
            "9999FF9",
            "9966699",
            "9996222",
            "F12488F",
            "6999996",
            "2622227",
            "691248F",
            "E11611E",
            "99F1111",
            "F88E11E",
            "688E996",
            "F122444",
            "6996996",
            "6997116",
            "000F000",
            "0000022",
            "1122448",
            "0220220",
        ],
    )
)


def text(s, x, y, c=15, step=6):
    x -= len(s) * step // 2 - 1
    for ch in s:
        for j, row in enumerate(alphabet.get(ch, "")):
            for i in range(4):
                if int(row, 16) & (8 >> i):
                    p.point((x + i, y + j), c)
        x += step


def stars(count, ymax):
    for _ in range(count):
        x = R(5, 315)
        y = R(5, ymax)
        c = rng.choice([5, 6, 6, 7, 8, 15])
        if R(15) == 0:
            line(6, x - 2, y, x + 2, y)
            line(7, x, y - 2, x, y + 2)
            c = 15
        p.point((x, y), int(c))


def hills(h, amp, c, step=4):
    vals = [
        (
            x,
            int(
                h
                + amp
                * (
                    sin(x * 0.038 + c) * 0.49
                    + sin(x * 0.084) * 0.21
                    + sin(x * 0.211) * 0.11
                    + rng.random() * 0.22
                )
            ),
        )
        for x in range(0, 325, step)
    ]
    p.polygon(vals + [(324, 193), (0, 193)], c)


def sea(y, xc):
    box(3, 0, y, 320, 192)
    for i in range(y, 192):
        w = 4 + (i - y) // 3
        for _ in range(2):
            x = xc + R(-w, w + 1)
            line(16 + (i - y) % 16, x - R(4, 23), i, x + R(3, 27), i)
        if i % 2 == 0:
            x = R(320)
            line(6, x, i, x + R(6, 72), i)


def title():
    init()
    stars(112, 114)
    disk(2, 159, 80, 61)
    for i in range(8):
        y = 84 + i * 6
        box(1, 93, y, 221, y + i // 3)
    hills(120, 12, 7)
    hills(126, 19, 5)
    hills(134, 22, 4)
    sea(132, 160)
    # Hand-cut oblique wordmark with a chrome bevel
    mask = Image.new("1", im.size)
    d = ImageDraw.Draw(mask)

    def glyph(x, verts, c=1):
        d.polygon([(x + u + (51 - v) // 4, 57 + v) for u, v in verts], c)

    glyph(
        20, [(0, 0), (58, 0), (54, 12), (35, 12), (35, 51), (19, 51), (19, 12), (0, 12)]
    )
    glyph(78, [(0, 0), (16, 0), (16, 51), (0, 51)])
    glyph(
        99,
        [
            (0, 0),
            (46, 0),
            (55, 9),
            (55, 41),
            (45, 51),
            (0, 51),
            (0, 18),
            (16, 18),
            (16, 39),
            (36, 39),
            (39, 36),
            (39, 15),
            (36, 12),
            (0, 12),
        ],
    )
    glyph(
        156,
        [
            (0, 51),
            (21, 0),
            (46, 0),
            (57, 51),
            (40, 51),
            (38, 41),
            (20, 41),
            (25, 30),
            (36, 30),
            (33, 12),
            (31, 12),
            (16, 51),
        ],
    )
    glyph(217, [(0, 0), (16, 0), (16, 39), (73, 39), (60, 51), (0, 51)])
    a = np.array(mask)
    for y in range(115, 50, -1):
        for x in range(315):
            if a[y, x]:
                for k in range(2, 7):
                    p.point((x - k // 2, y + k), 4 if k >= 5 else 6)
    for y, x in zip(*np.where(a)):
        j = y - 57
        c = 15 - j // 4 if j < 24 else 5 + (j - 24) // 3
        if not a[y - 1, x] or not a[y, x - 1]:
            c = 15
        elif not a[y + 1, x]:
            c = 10
        p.point((x, y), int(c))
    box(4, 77, 31, 229, 45)
    text("A M I G A   /   1 2 0 0", 153, 35, 15, 6)
    box(4, 52, 159, 253, 175)
    text("B E Y O N D   T H E   S U R F", 153, 164, 15, 6)
    return im


def city():
    init()
    stars(90, 95)
    disk(2, 206, 76, 62)
    for i in range(9):
        box(1, 140, 51 + i * 8, 270, 51 + i * 8 + i // 3)
    for layer in [7, 6, 5, 4]:
        x = -2
        while x < 320:
            w = R(6, 23)
            y = int(120 - (0.25 + abs(x - 193) / 172) * R(18, 96))
            if R(3) == 0:
                line(layer, x + 3, y, x + 3, y - R(5, 21))
            box(layer, x, y, x + w, 136)
            line(layer + 1, x + w, y, x + w, y + 35)
            if layer == 4:
                for j in range(y + 4, 131, 5):
                    if R(3) == 0:
                        line(rng.choice([7, 9, 16 + R(16)]), x + 2, j, x + w - 2, j)
            x += w + R(1, 5)
    # communication tower
    poly(
        4,
        88,
        133,
        98,
        63,
        94,
        58,
        94,
        53,
        99,
        51,
        101,
        21,
        103,
        51,
        108,
        53,
        108,
        58,
        104,
        63,
        115,
        133,
    )
    line(10, 101, 18, 101, 32)
    line(15, 94, 54, 108, 54)
    box(3, 0, 133, 319, 191)
    for x in range(-460, 820, 46):
        line(8, 160, 133, x, 200)
    for i, y in enumerate(
        [
            134,
            135,
            136,
            137,
            138,
            139,
            140,
            142,
            144,
            146,
            149,
            152,
            156,
            161,
            167,
            175,
            185,
        ]
    ):
        line(16 + i % 16, 0, y, 319, y)
    return im


def planet():
    init()
    stars(135, 130)
    disk(9, 201, 87, 76)
    disk(2, 201, 87, 75)
    disk(4, 206, 82, 73)
    disk(6, 63, 57, 16)
    disk(1, 68, 53, 16)
    for i in range(6):
        x = R(110, 155)
        y = R(95, 138)
        line(7, x, y, x + R(40, 130), y)
    for n in range(4):
        y = 127 + n * 12
        hills(y, 19, 8 - n, 3)
    hills(175, 19, 4)
    # solitary explorer
    disk(4, 108, 130, 5)
    line(14, 107, 125, 111, 126, 113, 129)
    box(4, 103, 135, 113, 150)
    box(4, 100, 137, 102, 147)
    poly(4, 103, 147, 113, 147, 116, 166, 111, 166, 108, 153, 106, 166, 101, 166)
    line(13, 112, 135, 114, 142, 113, 146)
    line(9, 113, 152, 115, 162)
    line(8, 102, 139, 100, 125)
    line(15, 110, 130, 112, 129)
    poly(10, 103, 134, 91, 134, 82, 130, 61, 132, 81, 132, 92, 136, 103, 136)
    text("THE FAR SHORE", 207, 82, 15, 9)
    return im


def ship():
    init()
    stars(110, 190)
    # sunset over an ice giant
    disk(2, 249, 241, 172)
    disk(3, 251, 249, 175)
    for i in range(16):
        y = R(142, 191)
        x = R(115, 315)
        line(rng.choice([5, 6, 7]), x, y, x + R(20, 130), y - 6)
    # plasma trails
    for y in [85, 111]:
        poly(8, 0, y - 1, 103, y - 7, 103, y + 7, 0, y + 1)
        for x in range(100):
            line(16 + (x // 5) % 16, x, y - x // 25, x, y + x // 25)
    # interceptor silhouette
    poly(
        4,
        54,
        49,
        89,
        51,
        166,
        78,
        201,
        76,
        228,
        86,
        286,
        95,
        297,
        100,
        272,
        106,
        168,
        113,
        76,
        156,
        49,
        156,
        95,
        119,
        74,
        114,
        74,
        106,
        96,
        98,
        74,
        90,
        74,
        80,
        103,
        75,
    )
    poly(10, 57, 50, 87, 52, 157, 77, 125, 80)
    poly(7, 74, 57, 92, 57, 142, 76, 120, 75)
    poly(5, 85, 81, 203, 78, 227, 87, 155, 96)
    poly(11, 99, 78, 201, 77, 223, 85, 183, 83, 151, 88)
    poly(8, 94, 95, 176, 83, 221, 86, 293, 99, 160, 105)
    poly(13, 121, 96, 178, 84, 219, 87, 281, 97, 195, 95, 150, 99)
    poly(4, 176, 92, 199, 83, 218, 85, 250, 94, 217, 96)
    poly(9, 186, 91, 202, 84, 217, 86, 238, 93, 211, 91)
    poly(15, 201, 85, 218, 86, 226, 89, 211, 87)
    poly(6, 94, 105, 143, 98, 191, 102, 285, 100, 269, 105, 163, 111, 120, 122, 98, 117)
    poly(12, 54, 154, 123, 105, 185, 104, 75, 154)
    poly(7, 66, 152, 119, 111, 137, 109, 78, 150)
    poly(10, 97, 145, 143, 112, 168, 109, 121, 134)
    poly(5, 125, 132, 152, 112, 164, 111)
    for y in [85, 111]:
        poly(5, 77, y - 6, 124, y - 5, 149, y, 121, y + 5, 77, y + 5)
        line(12, 77, y - 6, 125, y - 5, 149, y)
        box(9, 77, y - 4, 82, y + 4)
        box(15, 76, y - 3, 78, y + 3)
        for i in range(4):
            line(7, 89 + i * 5, y - 3, 86 + i * 5, y + 3)
    line(15, 252, 99, 295, 99)
    line(10, 239, 102, 275, 102)
    line(15, 102, 94, 114, 94)
    line(10, 106, 96, 116, 96)
    return im


def tunnel():
    x = X - 159.5
    y = Y - 95.5
    r = np.hypot(x, y)
    v = 620 / (r + 4) + np.arctan2(y, x) * 16 / pi + r * 0.054
    a = 16 + np.floor(v).astype(int) % 16
    a[r < 19] = 4
    return Image.fromarray(a.astype("uint8"))


def orbit():
    init()
    stars(78, 190)
    for i in range(16):
        x = 5 + i * 4
        y = 11 + i * 3
        p.rectangle((x, y, 319 - x, 191 - y), outline=16 + i)
    return im


def grid():
    init()
    stars(65, 150)
    for j in range(3):
        hills(152 + j * 13, 18, 7 - j)
    return im


def pack(data):
    from collections import defaultdict, deque

    dic = defaultdict(deque)
    out = bytearray()
    lits = bytearray()

    def flush():
        if lits:
            out.append(len(lits) - 1)
            out.extend(lits)
            lits.clear()

    i = 0
    while i < len(data):
        key = data[i : i + 3]
        D = dic[key]
        best = 2
        for j in reversed(D):
            if i - j > 65535:
                break
            if i + best >= len(data):
                break
            if data[i : i + best + 1] != data[j : j + best + 1]:
                continue
            n = best + 1
            while n < 130 and i + n < len(data) and data[i + n] == data[j + n]:
                n += 1
            if n > best:
                off = i - j
                best = n
            if n == 130:
                break
        if best > 2:
            flush()
            out.append(128 + best - 3)
            out.extend(struct.pack(">H", off))
            size = best
        else:
            lits.append(data[i])
            size = 1
            if len(lits) == 128:
                flush()
        for j in range(i, i + size):
            D = dic[data[j : j + 3]]
            D.append(j)
            if len(D) > 96:
                D.popleft()
        i += size
    flush()
    return out


if __name__ == "__main__":
    with open("maps.bin", "wb") as out:
        for fun in [title, city, ship, planet, orbit, grid, tunnel]:
            a = np.array(fun())
            a = np.pad(a, ((8, 8), (0, 0)), mode="edge")
            b = np.packbits(np.array([(a >> i) & 1 for i in range(5)]), axis=2)
            b = np.pad(b, ((0, 0), (0, 0), (2, 2)), constant_values=0)
            b[:, 1:] ^= b[:, :-1].copy()
            data = pack(b.tobytes())
            print(fun.__name__, len(data))
            out.write(data)

Path("reverse.bin").write_bytes(bytes(int(f"{n:08b}"[::-1], 2) for n in range(256)))
