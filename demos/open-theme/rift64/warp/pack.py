"""Pack the executable prefix with a shortest-path LZ parse and byte rANS."""

import math
import heapq
from collections import Counter


def choices(src):
    for i in range(len(src)):
        opts = []
        for n in range(2, min(63, len(src) - i) + 1):
            j = src.rfind(src[i : i + n], max(0, i - 16383), i + n - 1)
            if j < 0:
                break
            opts.append((i - j, (i - j).bit_length() - 1))
        yield opts


def model(counts, size, bits):
    # Assign spare slots to the symbol with the largest coding gain.
    freq = [int(counts[i] > 0) for i in range(size)]
    q = [(-count, i) for i, count in counts.items()]
    heapq.heapify(q)
    for _ in range((1 << bits) - sum(freq)):
        _, i = q[0]
        freq[i] += 1
        heapq.heapreplace(q, (-counts[i] * math.log2(1 + 1 / freq[i]), i))
    cum = 0
    table = []
    for f in freq:
        table.append((cum, f, bits))
        cum += f
    cost = [bits - math.log2(max(0.15, f)) for f in freq]
    return cost, bytes(freq), table


def compress(src):
    opts = list(choices(src))
    size = len(src)
    cost = [9.0] * 256 + [5.0] * 62
    extra = [4.0] * 14
    best = None
    # Reprice literals, length tokens and distance classes after each
    # shortest-path parse. Keep the smallest actual encoded stream.
    for _ in range(6):
        c = [0] * (size + 1)
        path = [None] * size
        for i in reversed(range(size)):
            v = cost[src[i]] + c[i + 1]
            p = 1
            q = 0
            for n, (dist, b) in enumerate(opts[i], 2):
                w = cost[254 + n] + extra[b] + b + c[i + n]
                if w < v:
                    v = w
                    p = n
                    q = dist
            c[i] = v
            path[i] = (p, q)
        i = 0
        items = []
        while i < size:
            p, q = path[i]
            items.append((src[i] if p == 1 else 254 + p, q))
            i += p
        cost, head, codes = model(Counter(x for x, q in items), 318, 11)
        extra, dh, distances = model(
            Counter(q.bit_length() - 1 for x, q in items if q), 14, 8
        )
        events = []
        for x, q in items:
            events.append(codes[x])
            if q:
                b = q.bit_length() - 1
                events.extend([distances[b], (q - (1 << b), 1, b)])
        result = head + dh + encode(events)
        if best is None or len(result) < len(best):
            best = result
    return bytearray(best)


def encode(events):
    r = 65536
    out = bytearray()
    for start, count, b in reversed(events):
        while r >= count << (24 - b):
            out.append(r & 255)
            r >>= 8
        r = ((r // count) << b) + r % count + start
    return r.to_bytes(4, "big") + out[::-1]


def drum(data):
    # Condition each gain index on the preceding one. The low five bits
    # still name exactly the same waveform, offset and sign.
    last = 4
    transitions = [Counter() for _ in range(8)]
    for value in data:
        level = value >> 5
        assert 1 <= level <= 7
        transitions[last][level] += 1
        last = level
    models = [model(row, 8, 8) for row in transitions[1:]]
    events = []
    last = 4
    for value in data:
        level = value >> 5
        events.extend((models[last - 1][2][level], (value & 31, 1, 5)))
        last = level
    return b"".join(row[1] for row in models) + encode(events)
