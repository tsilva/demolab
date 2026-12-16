"""Adapt the original 128 BPM score to two pulses, a wave bass and noise."""

from math import sin, tau

CHORDS = [(38,53,57,60,64), (34,53,57,62,65), (41,53,57,60,67),
          (36,52,55,60,62), (31,50,53,58,62), (33,52,55,57,61)]
FORM = [0,1,2,3, 1,4,0,3, 0,1,2,3, 1,4,0,5, 1,2,0,3, 4,1,0,5, 0,1,2,3, 1,3,0,0]
ARP = [1,3,2,4,2,3,1,2,1,3,4,2,3,2,4,3]
MELODY = [(81,79,77,76,74,72), (77,76,74,72,69,72),
          (81,84,86,84,81,79), (79,76,72,74,76,79)]
POSITION = [0,6,8,14,20,26]


def period(key, clock):
    hz = 440 * 2**((key-69)/12)
    return max(0, 2048-round(clock/hz)).to_bytes(2,'little')


def compose():
    score = bytearray()
    for tick in range(1024):
        beat, sub = divmod(tick,4)
        part, local = divmod(beat,32)
        bar, step = divmod(tick,32)
        chord = CHORDS[FORM[bar]]
        drums = 48 <= beat < 62 or 64 <= beat < 126 or 160 <= beat < 223
        lead = arp = noise = 0

        # The wave channel plays a bass pedal, ducking on the kick.
        bass = chord[0] if not step else 0
        if drums:
            bass = chord[0] + (12 if sub == 3 and beat % 2 else 0)
            if sub == 0:
                bass = 29
                noise = 2 if beat % 2 else 1
            elif sub == 2 or part >= 3:
                noise = 3 if sub == 2 else 4
        elif part in (1,4) and beat % 2 == 0 and not sub:
            noise = 1

        if part in (1,2,4,5) and local >= 28:
            noise = 5 if local < 30 else 2
        if not local and not sub:
            noise = 6

        count = 4 if part in (2,3,6) else 2
        if 16 <= beat < 248 and sub % (4//count) == 0:
            idx = (step*count//4) % 16
            if part not in (0,4,7) or idx % 3 == 0:
                arp = chord[ARP[idx]] + (24 if idx == 6 else 12)

        if part >= 3 and step in POSITION:
            j = bar % 4
            i = POSITION.index(step)
            lead = MELODY[j][i]-12
            if j == 3 and part in (3,5) and lead == 60:
                lead += 1
            if j == 3 and part == 7:
                lead = [65,62,0,0,0,0][i]
        elif part < 3 and step % 8 == 0:
            lead = chord[1+step//8]
        if beat >= 252:
            bass = 0
        score.extend((lead,arp,bass,noise))
    return score


def write_music(folder):
    folder.joinpath('music.bin').write_bytes(compose())
    # One page per frequency table, indexed directly by MIDI note * 2.
    for name,clock in [('pulse',131072), ('bass',65536)]:
        periods = b''.join(period(key,clock) for key in range(128))
        folder.joinpath(name+'.bin').write_bytes(periods)
    samples = [round(7.5 + 6*sin(i*tau/32) + 1.5*sin(2*i*tau/32)) for i in range(32)]
    folder.joinpath('wave.bin').write_bytes(bytes(a*16+b for a,b in zip(samples[::2],samples[1::2])))
