"""12-bit DAC ramps. The three inks at 1, 2 and 3 vary vertically."""

import os, struct, math
from pathlib import Path

os.chdir(Path(__file__).resolve().parent)


def ramp(keys, n):
    keys = [tuple(int(k, 16) for k in s) for s in keys.split()]
    for i in range(n):
        t = i * (len(keys) - 1) / (n - 1)
        j = min(len(keys) - 2, int(t))
        u = t - j
        yield sum(
            round(a * (1 - u) + b * u) << (8 - 4 * k)
            for k, (a, b) in enumerate(zip(keys[j], keys[j + 1]))
        )


colors = [
    (
        "102 216 626 e47 fc6 326 102",
        "ffe fe7 f96 f36 b17 718 105",
        "003 006 216 71a 514 103 001",
        "102 313 71a a29 e46 f86 439 45c 58d 7bf aff fff",
        "628 b3b f69 fc9 ffe fc9 f69 628",
    ),
    (
        "003 114 218 a2a f66 fc7 405",
        "ffd ffa fc4 f65 f16 c18 628",
        "003 004 108 208 106 103 002",
        "102 214 328 64b b2c f69 fca 73e 0ce 4ff 8ff fff",
        "318 529 63a f6f 9ff 6af 42a 318",
    ),
    (
        "001 003 115 126 237 358 6de",
        "8ff fff bff 8df 7ac 57a 448",
        "001 003 015 127 238 116 003",
        "001 113 225 348 49d 5ef f43 86d abf ddf f85 fff",
        "459 39e 7ff fff 7ff 69f 56e 459",
    ),
    (
        "001 114 226 448 96a e98 fb9",
        "fee ffc ffa fb6 f77 f37 a13",
        "001 004 216 534 304 104 102",
        "102 214 426 736 b54 a7a f34 f57 fc7 fba ffd fff",
        "004 227 a46 ffa f74 526 004",
    ),
    (
        "001 002 014 115 014 002 001",
        "002 024 048 06b 25d 27e 08f",
        "001 000",
        "001 113 126 138 37c 69e 9df fcf f7e f4d cfe fff",
        "113 126 128 25b 6ff 124 113 113",
    ),
    (
        "002 004 115 237 58a f78 515",
        "fee e96",
        "002 115",
        "001 113 225 337 56a 6ce aff f7f fcd ffd ffe fff",
        "216 117 317 516 717 617 417 216",
    ),
    (
        "003 106",
        "fff 0ff",
        "005 113",
        "001 113 225 337 56a 6ce aff f7f fcd ffd ffe fff",
        "104 214 517 d3a f77 fda fff 8ff 19d 126 114 104",
    ),
]


def words(v):
    return struct.pack(">" + str(len(v)) + "H", *v)


with open("colors.bin", "wb") as out:
    for a, b, c, f, g in colors:
        out.write(words([int(n, 16) for n in f.split()] + list(ramp(g, 16)) * 2))
        out.write(
            words([k for row in zip(*[ramp(z, 48) for z in [a, b, c]]) for k in row])
        )
Path("sine.bin").write_bytes(
    words([round(127 * math.sin(2 * math.pi * i / 256)) & 65535 for i in range(256)])
)
Path("fade.bin").write_bytes(
    bytes(round(x * y / 15) for y in range(16) for x in range(16))
)


def color(i):
    x = (i & 1) + ((i >> 1) & 2) + ((i >> 2) & 4)
    y = ((i >> 1) & 1) + ((i >> 2) & 2) + ((i >> 3) & 4)
    v = math.sin(x * math.pi / 4) + math.cos(y * math.pi / 4)
    return list(ramp("102 216 329 35c 1aa 7fe efd ff8 f96 e5b", 65))[round(32 + v * 16)]


Path("interference.bin").write_bytes(words([color(i) for i in range(64)]))
