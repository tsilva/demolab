"""Compile the light fields. The high two bits select a material, the low
six its position on a circular light track. No animation frames are stored."""

from pathlib import Path
from assetpack import encode
import numpy as np
from scipy.ndimage import gaussian_filter as blur, distance_transform_edt as edt
from PIL import Image, ImageDraw

W, H = 384, 208
Y, X = np.mgrid[:H, :W]
x, y = X - W // 2, Y - H // 2
r = np.hypot(x, y)
a = np.arctan2(y, x)
sin, cos, pi = np.sin, np.cos, np.pi
rng = np.random.default_rng(1200)
maps, inks = [], []


def noise(scale):
    n = blur(rng.normal(size=x.shape), scale)
    return n / n.std()


def ramp(colors, n=64):
    stops = np.array([list(bytes.fromhex(c)) for c in colors.split()])
    return np.stack(
        [
            np.interp(np.linspace(0, len(c) - 1, n), np.arange(len(c)), c)
            for c in stops.T
        ],
        axis=-1,
    )


def field(name, img, palette):
    img = img.astype("uint8")
    pal = np.vstack(palette)
    assert pal.shape == (256, 3)
    # Palette entry zero also surrounds the display.
    pal[0] = 0
    Image.fromarray(pal[img].astype("uint8")).save(name + ".png")
    inks.append(pal)
    maps.append(img)


def index(v):
    return np.clip(np.rint(v), 0, 63)


night = "01020b 080a21 191242 453675 935890 f48484 ffb56e fff4c2"
ice = "020515 04153b 083f6c 008ab0 31d7f0 aaffff ffffff"
fire = "080525 381257 98125a f32c42 ff9046 ffd66c ffffea"
metal = "080425 301454 c73380 ffb187 ffffd9 43def0 12498e 0b1440 080425"
laser = "04031b 100733 16105b 334cd5 00ddff ffffff 67ffff 096cce 102457 04031b"
flare = "130622 37104e 810d62 f21855 ff945e ffffe7 fff083 ff383a d81160 671358 130622"


def stars(amount):
    sky = np.zeros_like(r)
    for _ in range(amount):
        i, j = rng.integers(4, H - 4), rng.integers(4, W - 4)
        l = rng.uniform(5, 48)
        sky[i, j] = l
        if l > 46:
            sky[i - 3 : i + 4, j] += [2, 4, 10, 14, 10, 4, 2]
            sky[i, j - 3 : j + 4] += [3, 5, 12, 16, 12, 5, 3]
    return sky


def eclipse():
    # A warped accretion disc, an occulter and a tiny observer above the fjord.
    v = y + 18
    R = np.hypot(x, v)
    A = np.arctan2(v, x)
    n = noise(10) * 2 + noise(4) * 1.3 + noise(1) * 0.65
    sky = 4 + 30 * np.exp(-abs(v - 44) / 34) + n + stars(480)
    glow = np.maximum(0, R - 40)
    sky += 25 * np.exp(-glow / 10) + 10 * np.exp(-glow / 35)
    sky += np.exp(-abs(R - 56) / 12) * (3 + 2 * n + sin(A * 55) * 1.7)
    sky = np.where(R < 40, 1 + 0.0013 * R**2, sky)
    sky += 52 * np.exp(-abs(R - 40) / 1.35)
    img = index(sky)
    disk = v + 0.185 * x - 3
    d = abs(disk) / (1.3 + 0.028 * abs(x))
    disk_light = 61 - 12 * d + 6 * sin(d * 6 + 0.08 * x) + 2 * n
    img = np.where(d < 3.8, 128 + index(disk_light), img)
    img = np.where((R > 40) & (R < 42.1), 192 + (A * 10.18) % 64, img)
    for j in range(5):
        h = 141 + j * 6 - abs(x[0]) * (0.25 + 0.026 * j)
        for k in (3, 8, 24, 60):
            h += (
                np.interp(
                    X[0],
                    np.arange(0, W + k, k),
                    rng.normal(size=len(np.arange(0, W + k, k))),
                )
                * np.sqrt(k)
                * 0.76
            )
        h = np.rint(h)
        ridges = 22 - j * 4 + 2 * n + (np.gradient(h) > 0) * 4
        img = np.where(Y >= h, index(ridges), img)
    water = Y - 145
    u = noise(0.55) * 1.6 + noise(1.7)
    u = blur(u, (0, 3))
    lake = 6 + 18 * np.exp(-water / 30) + u * 2 + 25 * np.exp(-abs(x + u * 5) / 21)
    img = np.where(water > 0, index(lake), img)
    img = np.where(
        (water > 0) & (abs(x) < 14 + 0.34 * water + 5 * u) & (u > 0),
        128 + index(lake + 5),
        img,
    )
    rim = 168 + 0.38 * abs(x) + n * 1.1 + noise(2) * 2
    img = np.where(Y > rim, index(2 + n * 0.4 + np.maximum(0, 6 - (Y - rim) * 2)), img)
    p = Image.fromarray(img.astype("uint8"))
    b = ImageDraw.Draw(p)
    b.polygon([(181, 175), (184, 169), (193, 166), (199, 170), (201, 178)], 2)
    b.polygon(
        [
            (188, 168),
            (190, 159),
            (189, 154),
            (192, 151),
            (195, 154),
            (194, 161),
            (196, 168),
            (193, 168),
            (192, 162),
            (190, 168),
        ],
        1,
    )
    b.ellipse((190, 148, 194, 152), 2)
    b.line([(194, 150), (194, 152), (196, 156)], 170)
    b.polygon(
        [
            (193, 153),
            (182, 154),
            (176, 151),
            (168, 154),
            (177, 153),
            (184, 157),
            (191, 155),
        ],
        162,
    )
    field(
        "event",
        np.array(p),
        [
            ramp(night),
            ramp(ice),
            ramp(fire),
            ramp("ff6241 fffbbb ffffff ff7543 ff6241"),
        ],
    )


def title():
    # Bespoke forward-cut lettering, including the notch through the R.
    mask = Image.new("L", (W, H))
    b = ImageDraw.Draw(mask)

    def cut(points, ink=1):
        b.polygon([(u + 76 + (56 - v) // 4, v + 66) for u, v in points], ink)

    cut(
        [
            (0, 0),
            (57, 0),
            (67, 10),
            (67, 29),
            (56, 39),
            (68, 56),
            (45, 56),
            (31, 36),
            (21, 36),
            (21, 56),
            (0, 56),
            (0, 19),
            (21, 19),
            (21, 24),
            (44, 24),
            (47, 21),
            (47, 14),
            (0, 14),
        ]
    )
    cut([(74, 0), (95, 0), (95, 56), (74, 56)])
    cut(
        [
            (102, 0),
            (162, 0),
            (162, 14),
            (123, 14),
            (123, 21),
            (152, 21),
            (149, 35),
            (123, 35),
            (123, 56),
            (102, 56),
        ]
    )
    cut(
        [
            (168, 0),
            (225, 0),
            (225, 14),
            (206, 14),
            (206, 56),
            (185, 56),
            (185, 14),
            (168, 14),
        ]
    )
    m = np.array(mask) > 0
    d, outer = edt(m), edt(~m)
    ny, nx = np.gradient(d)
    l = 4 + stars(300) + noise(5) + 26 * np.exp(-abs(y) / 15) + 23 * np.exp(-outer / 5)
    l += (abs(y) < 1) * 20
    img = index(l)
    chrome = np.interp(
        Y + 0.02 * x,
        [65, 68, 83, 91, 92, 94, 99, 117, 122],
        [61, 43, 17, 5, 57, 38, 12, 31, 61],
    )
    chrome += 4 * cos(x * 0.14 + y * 0.12)
    chrome = np.where(d <= 2.3, 31 + ny * 27 + nx * 13, chrome)
    img[m] = 64 + index(chrome[m])
    img[(d > 0) & (d < 1.4)] = 128 + ((X[(d > 0) & (d < 1.4)] // 3) % 64)
    for s in (-1, 1):
        img[(abs(x) < 65) & (Y == 94 + s * 54)] = (
            192 + (x[(abs(x) < 65) & (Y == 94 + s * 54)] // 2) % 64
        )
    for u, v in [(89, 67), (223, 100), (292, 80)]:
        z = np.hypot(X - u, Y - v)
        img[(z < 2) | ((Y == v) & (z < 18)) | ((X == u) & (z < 5))] = 127
    # Five-pixel capitals with generous tracking below the logotype.
    glyphs = {
        "A": [14, 17, 31, 17, 17],
        "M": [17, 27, 21, 17, 17],
        "I": [31, 4, 4, 4, 31],
        "G": [15, 16, 23, 17, 15],
        "1": [4, 12, 4, 4, 14],
        "2": [30, 1, 14, 16, 31],
        "0": [14, 17, 17, 17, 14],
    }
    for j, c in enumerate("AMIGA1200"):
        for i, row in enumerate(glyphs[c]):
            for k in range(5):
                if row & (16 >> k):
                    img[134 + i, 138 + 12 * j + k + int(j >= 5) * 8] = 123
    field(
        "rift",
        img,
        [
            ramp(night),
            ramp("09032b 41135d d02c79 ff9a85 1768a3 5ed5ff ffffff"),
            ramp("327896 79ffff ffffff ffa681 ff3479 327896"),
            ramp(laser),
        ],
    )


def conduit():
    # Bend a square lattice around a twisting, ribbed shaft. Each ray carries
    # a phase along the shaft, so a moving light can pass through all ribs.
    t = a + 0.46 * np.log(6 + r)
    rad = r * (0.86 + 0.14 * cos(t * 4))
    z = 2.45 * np.log(1 + rad / 8)
    facet = (t * 16 / pi) % 1
    rings = z % 1
    axis = np.minimum(facet, 1 - facet)
    panel = np.minimum(rings, 1 - rings)
    value = 5 + 7 * sin(4 * t) + 8 * cos(8 * t) + 6 * cos(32 * t) + 6 * sin(z * 9)
    value += (axis < 0.08) * 11 + (panel < 0.08) * 9 + np.exp(-axis * 38) * 18
    value += (np.abs(rings - 0.4) < 0.02) * 7
    img = index(value)
    phase = z * 28
    tube = np.cos(t * 16) > 0.75
    img = np.where(tube, 64 + (phase + 22 * axis) % 64, img)
    img = np.where((panel < 0.038) | (axis < 0.026), 128 + (phase + axis * 4) % 64, img)
    img = np.where(
        (abs(facet - 0.5) < 0.087) & (rings > 0.23) & (rings < 0.8),
        192 + (phase + cos(t * 4) * 10) % 64,
        img,
    )
    img = np.where(rad < 6, 63, img)
    field(
        "hyper",
        img,
        [
            ramp("010312 0e0a33 332070 2760a0 33cbf0 ffffe9"),
            ramp(laser),
            ramp(flare),
            ramp(metal),
        ],
    )


def braid():
    # Intersection of parallel rays with three orbiting cylinders and
    # their satellite wires. The Copper chooses a new cross-section per line.
    theta = Y * 2 * pi / 207
    depth = np.full_like(r, -500)
    img = index(
        3
        + 17 * np.exp(-abs(x) / 68)
        + 6 * cos(x / 12)
        + 22 * np.exp(-abs(abs(x) - 105) / 3)
    )
    for j in range(3):
        t = theta + 2 * pi * j / 3
        for radius, offset, delta in [
            (29, 68, 0),
            (4, 102, 0.05),
            (2, 102, 0.14),
            (9, 53, 0.81),
        ]:
            dx = x - offset * cos(t + delta)
            nx = np.clip(dx / radius, -1, 1)
            nz = np.sqrt(1 - nx * nx)
            z = radius * nz + offset * sin(t + delta)
            hit = (abs(dx) <= radius) & (z > depth)
            spec = np.arctan2(nx, nz) + 0.41 * sin(t + delta)
            phase = 32 + spec * 26 + sin(5 * spec) * 3 + sin(t * 3) * 2
            color = 64 + (j if radius == 29 else (j + 1) % 3) * 64 + phase % 64
            color = np.where((nz < 0.25) | (abs(spec + 0.8) < 0.054), 63, color)
            color = np.where((abs(nx) < 0.085) & (radius > 10), 7, color)
            color = np.where((abs(nx) < 0.038) & (radius > 10), 61, color)
            img[hit], depth[hit] = color[hit], z[hit]
    field(
        "braid",
        img,
        [
            ramp("020319 13083b 403780 e55095 fffbc2"),
            ramp(metal),
            ramp("0c1027 03539b 21ddee ffffee 7c9ae4 1c1c56 00051c 963068 0c1027"),
            ramp(flare),
        ],
    )


def nebula():
    mist = noise(10) * 2 + noise(4) + noise(1) * 0.52
    u = abs(r - 73 - mist * 3.5)
    v = 1 + mist * 0.6 + stars(750) * 0.22 + 7 * np.exp(-u / 16) + 1.4 * cos(a * 3)
    v += ((abs(r - 76) < 0.45) | (abs(r - 84) < 0.5) & (cos(a * 120) > 0.2)) * 4
    v += (abs(r - 81) < 0.55) * (sin(a * 7) > 0.45) * 4
    pal = ramp("010110 070728 211046 612570 d84c79 ffb370", 16)
    img = np.clip(np.rint(v), 0, 15).astype("uint8")
    # Four upper planes encode the ages of the last four particle positions.
    layers = [pal]
    for i in range(1, 16):
        light = np.array(
            [[36, 55, 138], [34, 155, 241], [25, 247, 255], [255, 243, 210]]
        )[i.bit_length() - 1]
        layers.append(np.minimum(255, light + pal * 0.5))
    field("dust", img, layers)


def cathedral():
    # Build twelve concentric crowns of curved, mirror-finished petals. Two
    # directions of specular travel meet at the edge of every overlapping leaf.
    img = index(stars(900) + 8 + 3 * noise(4) + 6 * cos(a * 32) + 6 * sin(r * 0.39))
    for j in reversed(range(10)):
        radius = 11 * 1.36**j
        z = np.log(np.maximum(1, r) / radius)
        theta = a * 10 + j * pi + 2.7 * z
        u = ((theta / pi + 1) % 2) - 1
        v = (z - 0.13) * 2.12
        h = 1 - u**2 * 1.55 - v * v
        h = np.where(h > 0, np.sqrt(np.maximum(0, h)), 0)
        nx = u * 1.18
        t = 21 * nx + v * 9 + 13 * cos(3 * h + v) + 10 * sin(a * 4 + v)
        phase = (r * 0.54 + t + j * 7) % 64
        leaf = 64 + (j % 3) * 64 + phase
        leaf = np.where(h < 0.51, index(5 + 35 * h**3 + 11 * nx), leaf)
        leaf = np.where(
            (h < 0.28) & (h > 0.17), 128 + (r * 0.5 + j * 7 + u * 5) % 64, leaf
        )
        leaf = np.where((h > 0.49) & (h < 0.56), 63, leaf)
        leaf = np.where((abs(u) < 0.038) & (v > 0.15), 62, leaf)
        img = np.where(h > 0, leaf, img)
    img = np.where(r < 10, index(63 - r * 3), img)
    field(
        "shrine",
        img,
        [
            ramp("020219 10173d 273b8b 30ebfa ffffff"),
            ramp(metal),
            ramp(flare),
            ramp(laser),
        ],
    )


def compile_art():
    eclipse()
    title()
    conduit()
    braid()
    nebula()
    cathedral()
    pal = np.rint(np.array(inks) / 17).astype(int)
    rgb = pal[:, :, 0] * 256 + pal[:, :, 1] * 16 + pal[:, :, 2]
    Path("inks.bin").write_bytes(rgb.astype(">u2").tobytes())
    with open("light.bin", "wb") as out:
        for i, img in enumerate(maps):
            # Two radial projections are point-symmetric. Keep the centre
            # sample and ignore the unused outermost column in the reflection.
            data = img.ravel()
            if i == 3:
                # The other two thirds are cyclic permutations of the inks.
                data = data[: 69 * W]
            if i in (2, 5):
                data = data[: (H // 2) * W + W // 2 + 1]
            out.write(encode(np.diff(data, prepend=0).astype("uint8").tobytes()))


if __name__ == "__main__":
    compile_art()
