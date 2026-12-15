"""LZ parsing and static range asymmetric numeral systems (rANS) entropy coding."""

import struct
from collections import Counter, defaultdict, deque
from pathlib import Path
import math

H = lambda *v: struct.pack(">" + str(len(v)) + "H", *v)


def encode(stream):
    c = Counter(stream)
    p = {k: 1024 * v / len(stream) for k, v in c.items()}
    f = {k: max(1, round(v)) for k, v in p.items()}
    while sum(f.values()) > 1024:
        k = min((k for k in f if f[k] > 1), key=lambda k: p[k] / f[k])
        f[k] -= 1
    while sum(f.values()) < 1024:
        k = max(f, key=lambda k: p[k] / f[k])
        f[k] += 1
    t = 0
    base = {}
    table = bytearray()
    for k, n in sorted(f.items()):
        table.extend(H(k, n))
        base[k] = t
        t += n
    state = 65536
    bits = bytearray()
    for k in reversed(stream):
        while state >= f[k] * 16384:
            bits.append(state & 255)
            state >>= 8
        state = (state // f[k]) * 1024 + (state % f[k]) + base[k]
    return H(len(stream), len(f)) + table + struct.pack(">I", state) + bits[::-1]


def compress(raw):
    indices = defaultdict(deque)

    def match(i):
        best = 2
        offset = 0
        for j in reversed(indices[raw[i : i + 3]]):
            if i - j > 65535:
                break
            if i + best >= len(raw):
                break
            if raw[i : i + best + 1] != raw[j : j + best + 1]:
                continue
            n = best + 1
            while n < 129 and i + n < len(raw) and raw[i + n] == raw[j + n]:
                n += 1
            if n > best:
                best = n
                offset = i - j
            if n >= 129:
                break
        return best, offset

    i = 0
    cmd = []
    hi = []
    lo = []
    literal = []
    while i < len(raw):
        n, d = match(i)
        if d and match(i + 1)[0] > n + 1:
            d = 0
        if d:
            cmd.append(n)
            hi.append(d >> 8)
            lo.append(d & 255)
        else:
            n = 1
            cmd.append(0)
            literal.append(raw[i])
        for j in range(i, i + n):
            a = indices[raw[j : j + 3]]
            if len(a) > 160:
                a.popleft()
            a.append(j)
        i += n
    out = bytearray()
    for s in [cmd, hi, lo, literal]:
        a = encode(s)
        print(len(s), len(a))
        out.extend(a)
    return out
