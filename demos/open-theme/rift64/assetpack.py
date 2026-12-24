"""Static rANS for byte deltas. One 2048-entry model per image."""

from collections import Counter
import struct


def encode(stream):
    p = {k: 2048 * n / len(stream) for k, n in Counter(stream).items()}
    freq = {k: max(1, round(v)) for k, v in p.items()}
    while sum(freq.values()) > 2048:
        freq[min((k for k in freq if freq[k] > 1), key=lambda k: p[k] / freq[k])] -= 1
    while sum(freq.values()) < 2048:
        freq[max(freq, key=lambda k: p[k] / freq[k])] += 1
    base = {}
    table = bytearray(struct.pack(">IH", len(stream), len(freq)))
    t = 0
    for k, n in sorted(freq.items()):
        table.extend(struct.pack(">BH", k, n))
        base[k] = t
        t += n
    state = 65536
    bits = bytearray()
    for k in reversed(stream):
        f = freq[k]
        while state >= f * 8192:
            bits.append(state & 255)
            state >>= 8
        state = (state // f) * 2048 + state % f + base[k]
    return table + struct.pack(">I", state) + bits[::-1]
