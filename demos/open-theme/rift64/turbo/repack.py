"""Losslessly transcode the existing RIFT64 MDCT coefficients for the 68020."""

from pathlib import Path


def coefficients(tape):
    """Read the adaptive binary range stream used by compact/tape.bin."""
    code = int.from_bytes(tape[:4], "big")
    stream = iter(tape[4:])
    span = 0xFFFFFFFF
    probabilities = [2048] * 96

    def bit(context):
        nonlocal code, span
        p = probabilities[context]
        split = (span >> 12) * p
        one = int(code >= split)
        if one:
            code -= split
            span -= split
            probabilities[context] -= p >> 5
        else:
            span = split
            probabilities[context] += (4096 - p) >> 5
        if span < 1 << 24:
            span <<= 8
            code = (code << 8) | next(stream)
        return one

    history = [0] * 256
    for block in range(1314):
        left = 0
        for band in range(256):
            left = history[band] = bit(4 * (band // 16) + 2 * left + history[band])
            if left:
                sign = bit(64)
                node = 1
                for _ in range(5):
                    node = node * 2 + bit(64 + node)
                yield block * 256 + band, node - 31, sign


def repack(tape):
    # Each context byte selects a gap model (low nibble) and a magnitude
    # model (high nibble). The recording changes models at block 390.
    models = Path(__file__).with_name("models.bin").read_bytes()
    tables = [models[i : i + 41] for i in range(512, 840, 41)]
    tables += [models[i : i + 23] for i in range(840, 1024, 23)]
    if len(models) != 1024 or any(sum(row) != 256 for row in tables):
        raise ValueError("Invalid rANS tables")

    events = []

    def symbol(model, value):
        row = tables[model]
        if not 0 <= value < len(row) or not row[value]:
            raise ValueError("Coefficient outside the RIFT64 model")
        events.append((sum(row[:value]), row[value], 8))

    previous = -1
    for index, magnitude, sign in coefficients(tape):
        # The decoder reads a gap immediately after the previous nonzero
        # coefficient, even if the gap crosses a block boundary.
        gap = index - previous - 1
        bits = max(0, gap.bit_length() - 3)
        context = (previous + 1) % 256 + 256 * (previous >= 390 * 256)
        symbol(models[context] & 15, (gap >> bits) + 4 * bits)
        events.append((gap % (1 << bits), 1, bits))
        context = index % 256 + 256 * (index >= 390 * 256)
        symbol(models[context] >> 4, magnitude - 10)
        events.append((sign, 1, 1))
        previous = index
    if len(events) != 4 * 23300:
        raise ValueError("Unexpected coefficient count for turbo/stream.s")

    # Byte rANS encodes in reverse, so the player only reads forward.
    state = 1 << 16
    out = bytearray()
    for start, frequency, bits in reversed(events):
        while state >= frequency << (24 - bits):
            out.append(state & 255)
            state >>= 8
        state = ((state // frequency) << bits) + state % frequency + start
    return models + state.to_bytes(4, "big") + bytes(reversed(out))
