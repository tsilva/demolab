"""Small CPU lookup tables and the playback codec's state transitions."""

import math
import struct

with open("tables.bin", "wb") as f:
    for i in range(256):
        f.write(struct.pack(">h", round(127 * math.sin(math.tau * i / 256))))
    for i in range(16):
        for j in range(16):
            f.write(bytes([round(i * j / 15)]))
    for scale in range(64):
        for j, (delta, change) in enumerate(
            zip([0, 1, 2, 4, 0, -1, -2, -4], [-3, -1, 2, 8] * 2)
        ):
            d = round(delta * 1.082**scale)
            if j == 4:
                d = -1
            f.write(struct.pack(">hH", d, min(63, max(0, scale + change)) * 32))
    # Modulo and scroll lookup for horizontal displacement.
    for i in range(96):
        f.write(struct.pack(">hH", (i // 16 - 1) * 2, (15 - i % 16) * 17))
    for i in range(256):
        f.write(struct.pack(">H", i * 207 // 256))
    # Perspective factors for a signed depth relative to the camera.
    for i in range(-128, 128):
        f.write(struct.pack(">H", round(256 * 190 / (240 + i))))
    # A (3, 5) torus knot, with a second strand wrapped around its core.
    for i in range(300):
        t = i * math.tau / 300
        radius = 68 + 24 * math.cos(5 * t) + 6 * math.cos(37 * t)
        for v in (
            radius * math.cos(3 * t),
            radius * math.sin(3 * t),
            30 * math.sin(5 * t) + 6 * math.sin(37 * t),
        ):
            f.write(struct.pack(">b", round(v)))
