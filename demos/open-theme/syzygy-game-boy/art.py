"""Generate four-shade artwork and small, shared tile dictionaries for the DMG."""
from math import cos, sin, tau, pi
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.spatial.distance import cdist


Y, X = np.mgrid[:128, :160]
x, y = X - 79.5, Y - 63.5
radius = np.hypot(x, y)
angle = np.arctan2(y, x)
dither = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16


def shade(light, strength=0.75):
    return np.clip(np.floor(light + .5 + strength * (dither[Y % 4, X % 4] - .5)), 0, 3).astype('uint8')


def sky(seed, stars):
    rng = np.random.default_rng(seed)
    pixels = np.zeros(X.shape)
    for _ in range(stars):
        i, j = rng.integers([2, 2], [158, 126])
        pixels[j, i] = rng.integers(1, 4)
        if rng.random() < .08:
            pixels[j, i-1:i+2] += 1
            pixels[j-1:j+2, i] += 1
    return pixels


def eclipse(ending):
    rng = np.random.default_rng(413)
    cy = 37 if ending else 49
    r = np.hypot(x, Y-cy)
    a = np.arctan2(Y-cy, x)
    edge = r - (29 if ending else 26)
    wisps = np.sin(64*a + .28*r) + np.sin(93*a - .07*r) + np.cos(170*a)
    light = sky(123, 130) + (.2 + 1.8*np.exp(-abs(Y-72)/11)) * np.exp(-abs(x)/87)
    light += (2.8 + 1.2*wisps) * np.exp(-abs(edge)/11) + 3*np.exp(-abs(edge)/3)
    light[edge < 0] = 0
    glint = np.hypot(x*.34, Y-cy+26)
    light += np.maximum(0, 3.8-glint*.8)
    if ending:
        wave = np.sin(Y*17 + x*.06)*4 + rng.normal(0, 2, X.shape)
        reflection = np.hypot(x+wave, (Y-74)*1.3-37)
        water = (.64 + 2.2*np.exp(-abs(x+wave)/19) + 1.7*np.exp(-abs(reflection-29)/7))
        water *= rng.random((128, 1))*.8 + .35 + .26*np.sin(x*.45+Y*12)
        light[Y >= 74] = water[Y >= 74]
    else:
        for i in range(3):
            ridge = 80 + i*5 - (abs(x)/80)**.65 * (31-4*i)
            for scale, amp in [(20, 13), (6, 6), (2, 2)]:
                ridge += np.interp(X, np.arange(0, 180, scale), rng.uniform(-amp, amp, len(range(0,180,scale))))
            ridge = np.maximum(37, ridge)
            light = np.where(Y >= ridge, (2-i)*.72 + np.exp(-abs(Y-ridge)/2)*.9, light)
        light[Y >= 87] = 0
        path = abs(x - np.sin(Y*.24)*1.3)
        light += (Y >= 82) * np.maximum(0, 1.7 - path/(1+np.maximum(Y-82,0)*.13))
        light[(Y > 91) & (Y < 113)] *= .22
    return shade(light)


def city():
    rng = np.random.default_rng(712)
    light = sky(89, 80) + np.maximum(0, Y-5)*.032
    disc = np.hypot(x, Y-53) < 27
    light[disc & ((Y < 54) | (Y % 6 < 4))] = 3.4
    image = Image.fromarray(shade(light))
    draw = ImageDraw.Draw(image)
    for layer in range(3):
        for side in (-1, 1):
            u = 7 + layer*8
            while u < 90:
                width = int(rng.integers(5, 11)) + layer*3
                height = int(11 + u*.52 + rng.integers(0, 25) - layer*6)
                left = 80 + side*u - (width if side < 0 else 0)
                right, top = left+width-1, 85-height
                draw.rectangle((left, top, right, 85), fill=max(0, 1-layer))
                draw.line((left, top, right, top), fill=2)
                edge = left if side == 1 else right
                draw.line((edge, top, edge, 85), fill=2)
                if width > 8:
                    draw.line((left+3, top-7, left+3, top), fill=0)
                    draw.point((left+3, top-8), fill=3)
                for j in range(top+3, 84, 3):
                    for i in range(left+2, right-1, 3):
                        if rng.random() > .53:
                            draw.line((i, j, i+1, j), fill=int(rng.integers(1, 4)))
                u += width
    draw.rectangle((0, 85, 159, 127), fill=0)
    for i in range(-10, 11):
        draw.line((80+i, 85, 80+i*20, 127), fill=3 if abs(i) == 2 else 1)
    for j in (86, 88, 91, 96, 104, 117):
        draw.line((0, j, 159, j), fill=2)
    return np.asarray(image)


def orrery(t):
    # Nested armatures tumble around a glowing gas planet.
    image = Image.new('L', (160,128))
    draw = ImageDraw.Draw(image)
    arcs = []
    for i in range(5):
        a = i*2.4 + t*.5
        tilt = .36 + .31*sin(2*a + .41*i)
        size = 25 + i*9
        points = []
        for j in range(97):
            u = tau*j/96
            dx, dy = size*cos(u), size*sin(u)*tilt
            points.append((round(80+dx*cos(a)-dy*sin(a)), round(64+dx*sin(a)+dy*cos(a))))
        arcs.append(points)
        draw.line(points, fill=1, width=4)
        draw.line(points, fill=3, width=2)
    draw.ellipse((63,47,97,81), fill=3)
    draw.ellipse((65,49,95,79), fill=2)
    draw.ellipse((69,51,95,77), fill=1)
    draw.ellipse((76,53,95,74), fill=0)
    for i, arc in enumerate(arcs):
        draw.line(arc[48:], fill=3, width=2)
        for j in range(0, 96, 24):
            u, v = arc[j]
            draw.rectangle((u-1,v-1,u+1,v+1),fill=3)
    return np.asarray(image)


def passage(t, temple):
    if temple:
        # Repeated square apertures and stepped crossbars.
        a, b = np.abs(x), np.abs(y)
        r = np.maximum(a,b)
        f = np.minimum(a,b)/r
        z = np.log2(r/8)*1.48 - t/tau
        panel = (f*9) % 1
        face = (z % 1 < .37) & (panel < .78)
        hole = (z % 1 > .08) & (z % 1 < .26) & (panel > .18) & (panel < .61)
        value = face*(1.9 + .85*(a < b)) - hole*2.6
        value += (z % 1 < .044)*2 + ((panel < .06) & (z % 1 < .86))*1.6
        value += (f > .97)*1.4
    else:
        a = angle + .22*np.log(radius) - t/6
        r = radius*np.cos((a+pi/6) % (pi/3) - pi/6)
        z = np.log2(r/8)*2.1 - t/tau
        seam = np.abs((z+.5)%1-.5)
        value = np.maximum(0, 3.7-seam*20)
        value += (z % 1 < .38)*((a*24/pi)%1 < .62)*1.25
        value += (abs(np.sin(a*3)) < .07)*2
        value += (abs(np.sin(a*12)) < .1)*.86
    return shade(value*np.clip(r/15, .12, 1) + 3*np.exp(-r/6), .25)


def bloom(t):
    value = np.zeros(x.shape)
    for i in range(7):
        a = 5*angle + t + i*.38 + .65*np.sin(radius*.07 + i*.25)
        r = (9 + i*6.4)*(1+.29*np.cos(a)+.045*np.sin(2*a))
        ridge = np.abs(radius-r)
        value += np.maximum(0, 3.5-ridge*1.54)
    return shade(value + 3.5*np.exp(-radius/7), .32)


def crystal(t):
    # A rotating bipyramid with receding facets reflected about its axis.
    image = Image.new('L', (160,128))
    draw = ImageDraw.Draw(image)
    for layer in range(4):
        size = 1 - layer*.215
        ring = []
        for i in range(7):
            a = (i*tau+t)/6 + layer*.35
            ring.append((80+size*55*cos(a),64+size*(20*sin(a)+7*cos(a))))
        for side in (-1, 1):
            tip = (80+side*9*size, 64+side*61*size)
            for i in sorted(range(6),key=lambda j:ring[j][1]+ring[j+1][1]):
                a,b = ring[i:i+2]
                color = int(1.9+1.66*cos((tau*i+t)/6+1.4*side+layer*2))
                draw.polygon([tip,a,b],fill=color,outline=3-color)
                mid = ((a[0]+b[0])/2,(a[1]+b[1])/2)
                draw.polygon([tip,mid,b],fill=(color+1)%4)
    return np.asarray(image)


def tiles(pixels):
    return pixels.reshape(-1,16,8,20,8).transpose(0,1,3,2,4).reshape(-1,64)


def encode(pixels):
    rows = pixels.reshape(-1,8)
    return np.stack([np.packbits(rows & 1,axis=1),np.packbits(rows >> 1,axis=1)],axis=1).tobytes()


def dictionary(frames, limit):
    # Farthest-first representatives preserve rare bright edges. Refine them
    # against all frames together, retaining a pure black background tile.
    blocks = tiles(np.array(frames)).astype('float32')
    table = np.zeros((limit,64), dtype='float32')
    nearest = np.full(len(blocks), np.inf)
    for i in range(1,limit):
        nearest = np.minimum(nearest, ((blocks-table[i-1])**2).sum(axis=1))
        table[i] = blocks[nearest.argmax()]
    for _ in range(6):
        indices = cdist(blocks,table,'sqeuclidean').argmin(axis=1)
        total = np.zeros_like(table)
        np.add.at(total,indices,blocks)
        counts = np.bincount(indices,minlength=limit)
        used = counts > 0
        used[0] = False
        table[used] = total[used]/counts[used,None]
    table = np.rint(table).astype('uint8')
    indices = cdist(blocks,table,'sqeuclidean').argmin(axis=1)
    return encode(table) + (indices.astype('uint8') ^ 128).tobytes()


def main():
    for name, pixels in [('dawn',eclipse(False)), ('city',city()), ('dusk',eclipse(True))]:
        Path(name+'.bin').write_bytes(dictionary([pixels],224))
    for name, scene in [('orrery',orrery), ('transit',lambda t: passage(t,False)),
                        ('temple',lambda t: passage(t,True)), ('bloom',bloom), ('crystal',crystal)]:
        frames = [scene(tau*i/15) for i in range(15)]
        Path(name+'.bin').write_bytes(dictionary(frames,208))


if __name__ == '__main__':
    main()
