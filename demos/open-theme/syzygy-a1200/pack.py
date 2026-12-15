import struct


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
