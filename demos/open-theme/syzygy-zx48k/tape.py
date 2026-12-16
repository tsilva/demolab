"""Write standard-speed ROM loader audio and check the sampled data pulses."""
from pathlib import Path
from itertools import groupby
import wave

RATE=44100
CLOCK=3500000

def blocks(tape):
    pos=0
    while pos<len(tape):
        size=int.from_bytes(tape[pos:pos+2],'little')
        data=tape[pos+2:pos+2+size]
        assert len(data)==size and size>=2
        check=0
        for b in data:check^=b
        assert check==0
        yield data
        pos+=2+size

def pulses(data):
    for _ in range(8063 if data[0]==0 else 3223):yield 2168
    yield 667
    yield 735
    for b in data:
        for i in range(7,-1,-1):
            t=1710 if b&(1<<i) else 855
            yield t
            yield t

def render(data):
    samples=bytearray()
    level=24
    ticks=0
    for duration in pulses(data):
        ticks+=duration
        count=(ticks*RATE+CLOCK//2)//CLOCK-len(samples)
        samples.extend(bytes([level])*count)
        level=256-level
    return samples

def verify(data,samples):
    # Decode the PCM by run length, independently of the fractional sample clock.
    lengths=[sum(1 for _ in run) for _,run in groupby(samples)]
    sync=next(i for i,n in enumerate(lengths) if n<12)
    assert sync in (8063,3223) and all(26<=n<=28 for n in lengths[:sync])
    assert 8<=lengths[sync]<=9 and 9<=lengths[sync+1]<=10
    body=lengths[sync+2:]
    assert len(body)==16*len(data)
    for i,byte in enumerate(data):
        value=0
        for j in range(8):
            k=i*16+2*j
            total=body[k]+body[k+1]
            assert 21<=total<=22 or 43<=total<=44
            value=(value<<1)|(total>30)
        assert value==byte

if __name__=='__main__':
    with wave.open('Syzygy-load.wav','wb') as out:
        out.setparams((1,1,RATE,0,'NONE',''))
        out.writeframes(bytes([128])*RATE)
        for block in blocks(Path('Syzygy.tap').read_bytes()):
            samples=render(block)
            verify(block,samples)
            out.writeframes(samples)
            # One last transition closes the final checksum pulse before silence.
            out.writeframes(bytes([256-samples[-1]])*(RATE//1000))
            out.writeframes(bytes([128])*RATE)
