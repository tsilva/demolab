"""Build the 64 KiB Syzygy cartridge with RGBDS in a working copy."""

from math import cos, sin, tau
from pathlib import Path
import random
import subprocess

import numpy as np
from PIL import Image, ImageDraw

import art
import score


def sprites():
    image = Image.new("L", (80,16))
    pen = ImageDraw.Draw(image)
    glyphs = {
        'S': [(9,0),(2,0),(0,2),(2,4),(7,4),(9,5),(7,7),(0,7)],
        'Y': [(0,0),(5,4),(9,0),(5,4),(5,7)],
        'Z': [(0,0),(9,0),(0,7),(9,7)],
        'G': [(9,1),(8,0),(2,0),(0,2),(0,5),(2,7),(7,7),(9,5),(9,4),(5,4)]
    }
    for i,letter in enumerate("SYZYGY"):
        pen.line([(13*i+2+x,y) for x,y in glyphs[letter]],fill=3)
    for i in range(4):
        x = i*8+3
        pen.point((x,11),fill=min(3,1+i))
        if i >= 2:
            pen.line((x-i+1,11,x+i-1,11),fill=2)
            pen.line((x,12-i,x,10+i),fill=2)
            pen.point((x,11),fill=3)
    tiles = np.asarray(image).reshape(2,8,10,8).transpose(0,2,1,3)
    return art.encode(tiles.reshape(-1,64)[:14])


def trajectory(scene):
    # The 30 particles sample one loop at different phase offsets.
    rng = random.Random(890)
    table = bytearray()
    for i in range(128):
        t = i*tau/128
        if scene in (0,7):
            r = (29 if scene == 7 else 26) + 10 + 7*cos(t*5)
            x, y = 80+r*cos(t), (45 if scene == 7 else 57)+r*sin(t)
        elif scene == 1:
            x, y = 80+61*cos(t), 72+39*sin(2*t+.45)
        elif scene in (2,3):
            r = 5+(i%16)**2*.32
            a = (i//16)*2.4 + (i%16)*.017
            x, y = 80+r*cos(a), 72+r*sin(a)
        elif scene == 4:
            r = 41+16*cos(5*t)
            x, y = 80+r*cos(t), 72+r*sin(t)
        elif scene == 5:
            x, y = 80+74*cos(t), 28+14*sin(3*t)+rng.randrange(3)
        else:
            x, y = 80+60*cos(t), 72+26*sin(t)+14*cos(3*t)
        table.extend((round(y+13) % 256, round(x+5) % 256))
    return table


def road():
    # Remap the road's scanlines to make its grid travel toward the viewer.
    # Each phase occupies 64 bytes so the CPU can index it with a shift.
    rows = bytearray()
    lines = [1,3,6,11,19,32,52]
    for frame in range(32):
        stripes = {round(a*(b/a)**(frame/32)) for a,b in zip(lines,lines[1:])}
        for y in range(64):
            source = min(42,y)
            if y in stripes:
                source = min(lines[:-1], key=lambda line: abs(line-y))
            elif source in lines:
                source += 1
            rows.append((source-y-8) % 256)
    return rows


def main():
    art.main()
    score.write_music(Path('.'))
    Path('sprites.bin').write_bytes(sprites())
    Path('paths.bin').write_bytes(b''.join(trajectory(i) for i in range(8)))
    Path('road.bin').write_bytes(road())
    Path('sine.bin').write_bytes(bytes(round(5*sin(i*tau/256)) % 256 for i in range(256)))
    subprocess.run(['rgbasm','-o','show.o','show.asm'],check=True)
    subprocess.run(['rgblink','-m','show.map','-n','show.sym','-p','255','-o','Syzygy.gb','show.o'],check=True)
    subprocess.run(['rgbfix','-v','-p','255','-m','1','-t','SYZYGY','Syzygy.gb'],check=True)
    rom = Path('Syzygy.gb').read_bytes()
    assert len(rom) == 65536 and rom[0x147:0x149] == bytes((1,1))
    print('Syzygy.gb',len(rom),'bytes')


if __name__ == '__main__':
    main()
