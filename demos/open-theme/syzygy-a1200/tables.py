from pathlib import Path
import math, struct
from math import *


def words(a):
    return b"".join(struct.pack(">H", v & 65535) for v in a)


Path("sine.bin").write_bytes(
    words([round(127 * sin(i * pi / 128)) for i in range(256)] * 2)
)
Path("fade.bin").write_bytes(
    bytes(
        round(x * y / 15 if y <= 15 else x + (15 - x) * (y - 15) / 16)
        for y in range(32)
        for x in range(16)
    )
)
