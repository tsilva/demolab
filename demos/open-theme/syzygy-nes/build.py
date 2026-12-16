"""Reinterpret world.metal as CNROM tile pages. Build with Python 3, numpy, dasm."""
from pathlib import Path
import numpy as np
from math import *
import subprocess,os

# Score constants from the Apple Silicon original.
harmony=[[38,53,57,60,64],[34,53,57,62,65],[41,53,57,60,67],[36,52,55,60,62],[31,50,53,58,62],[33,52,55,57,61]]
form=[0,1,2,3,1,4,0,3,0,1,2,3,1,4,0,5,1,2,0,3,4,1,0,5,0,1,2,3,1,3,0,0]
arp=[1,3,2,4,2,3,1,2,1,3,4,2,3,2,4,3]
phrase=[[81,79,77,76,74,72],[77,76,74,72,69,72],[81,84,86,84,81,79],[79,76,72,74,76,79]]
def song():
    out=bytearray()
    for s in range(1024):
        b=s//4;part=b//32;j=b//8%4;pos=s%32;c=harmony[form[s//32]]
        drum=48<=b<62 or 64<=b<126 or 160<=b<223
        fast=part in (2,3,6)
        k=(s if fast else s//2)%16
        glass=c[arp[k]]+12+12*(k==6)
        if b<16 or b>=248 or (part in (0,4,7) and k%3):glass=0
        if not fast and s%2:glass=0
        m=sum(pos>=v for v in [6,8,14,20,26])
        lead=phrase[j][m]
        if part in (3,5) and j==3 and lead==72:lead=73
        if part==7 and j==3:lead=77 if m==0 else 74
        if part<3:lead=c[1+(pos//8)] + (12 if part==2 else 0)
        if part in (4,7):lead-=12
        if part==7 and j==3 and m>1:lead=0
        bass=c[0]+12*(drum and s%8==7)
        noise=0
        if drum:noise=[8 if b%2 else 13,2 if part>=3 else 0,3,2 if part>=3 else 0][s%4]
        if part in (1,4) and s%8==0:noise=13
        if part in (1,2,4,5) and b%32>=28:noise=7
        out.extend((lead,glass,bass+12 if b<254 else 0,noise))
    return out
def gap(x):return abs(x-round(x))
def scene(p,x,y):
    # World coordinates in pixels, center origin. Color groups are 16x16.
    a=atan2(y,x);r=hypot(x,y)
    if p in (0,7):
        h=24;d=hypot(x,y+17);t=atan2(y+17,x);u=abs(x)
        if y>=h:
            z=y-h
            if not p:
                cliff=18+z*.87+4*sin(z*.56)+2*sin(z*1.6)
                if u>cliff:return [1,1,2,1,0,2,3][int(4*sin(.1*x)+3*sin(y*.28+x*.29)+y*.22)%7]
                return (2+int(u<2)) if u<2+z*.13 else int(z<5)
            v=sin(.136*x+4*cos(.47*y)+2*sin(.17*y))+.34*sin(.48*x+y)
            if u<18+z*.29+v*15:return [2,3,2,1,3,1,0,2][int(z+.9*v)%8]
            return int(z%4<1 or v>.94)
        if d<33:return 0
        if d<35:return 3
        if d<38:return 2
        if d<45+7*sin(37*t)+3*cos(65*t)+4*sin(t*9):return 3 if d<40 else 2
        if d<60+12*sin(23*t):return 1
        if y>=h-2:return 3
        if y>11-7*sin(x*.057)-3*sin(x*.22)-.05*u and not p:return 2 if y<13-7*sin(x*.057)-3*sin(x*.22)-.05*u else 1
        return int(y>-5)
    if p==1:
        if r<12:return 3 if r>10 or r<4 else 2
        for i in range(6):
            b=.29+i*pi/3.6
            u=x*cos(b)+y*sin(b);v=y*cos(b)-x*sin(b)
            q=hypot(u,v/(.31+i*.041))-(36+i*11)
            if abs(q)<3.6:return 3 if abs(q)<1.15 else (1 if q<0 else 2)
        return 2 if gap(r/21)<.028 and r<88 else 0
    if p==2:
        if r<5:return 3
        f=a*3/pi
        z=log2(r*cos((f-round(f))*pi/3))*1.47+.045*sin(a*12)
        if gap(f+.5)<.013 or gap(z)<.048:return 3
        if gap(z+.12)<.065:return 2
        if gap(6*f+.27*z)<.07:return 1
        return 1+int(z*4+f*3)%3 if gap(z+.34)<.112 else 0
    if p==3:
        v=max(abs(y),abs(x))
        if v<5:return 3
        z=log2(v)*1.59
        f=min(abs(x),abs(y))/v
        if f>.97 or gap(z)<.04:return 3
        if gap(f*4)<.18:return 2 if gap(z*4)<.14 else 1
        if gap(z+.13)<.07:return 2
        return 3 if gap(f*12)<.145 and gap(z*4)<.13 else 0
    if p==4:
        k=a*8-.062*r
        w=r/(60+22*cos(k)+9*sin(2*k))
        if r<6:return 3
        if w<1.17:return [3,3,1,2,2,1,0,1,1,0][int(w*34+sin(k*3))%10]
        return 0
    if p==5:
        if y>23:
            d=y-18
            if gap(x/d*1.5)<.05 or gap(26/d)<.039:return 2 if abs(x)>d*1.6 else 3
            return int(abs(x)>d*1.6)
        if abs(x)<39:
            return (3 if y<-5 else 2) if hypot(x,y+10)<31 and y%6>1 else int(y>7)
        i=int((x+160)//13)
        dy=y-14+(i*91%57)+abs(x)*.28
        if dy<0:return int(y>4)
        if dy<2 or (x+160)%13<1:return 3
        if (x+160)%13<3:return 1
        return 2 if int(dy)%6<2 and x%4<2 else 0
    if p==6:
        if abs(r-84)<.95 or abs(y)<.75 and abs(x)>69:return 2
        for i in range(4):
            aa=atan2(y,x)*3/pi
            u=hypot(x,y)*cos(pi/3*(aa-round(aa)))
            if u>66:return 0
            if u>63:return 3
            w=abs(hypot(x,y)*sin(pi/3*(aa-round(aa))))
            if w<1.4:return 2
            x,y=(u-43)*2.12,(w-14)*2.12
        return 1+int(u)%3
def pattern(t):
    return b''.join(np.packbits((t>>b)&1).tobytes() for b in (0,1))
def page(p):
    screen=np.zeros((240,256),dtype=np.uint8)
    for y in range(24,216):
        for x in range(256):screen[y,x]=scene(p,x-127.5,y-119.5)
    # Weighted farthest-first selection keeps rare contours and common tiles.
    t=screen.reshape(30,8,32,8).transpose(0,2,1,3).reshape(-1,64)
    unique,ids,count=np.unique(t,axis=0,return_inverse=True,return_counts=True)
    ids=ids.flatten()
    u=unique.astype(np.int16)
    dist=np.full(len(u),99999);assign=np.zeros(len(u),dtype=np.uint8)
    weight=np.sqrt(count+1)
    pick=0;bank=bytearray()
    for i in range(min(len(u),224)):
        bank.extend(pattern(unique[pick]))
        delta=((u-u[pick])**2).sum(axis=1)
        assign[delta<dist]=i
        dist=np.minimum(delta,dist)
        pick=int(np.argmax(dist*weight))
    bank.extend(bytes(224*16-len(bank)))
    letters=['01111 10000 10000 01110 00001 00001 11110','10001 10001 01010 00100 00100 00100 00100','11111 00001 00010 00100 01000 10000 11111','01110 10001 10000 10111 10001 10001 01110']
    logo=np.zeros((16,96),dtype=np.uint8)
    for i,n in enumerate([0,1,2,1,3,1]):
        for y,s in enumerate(letters[n].split()):
            for x,v in enumerate(s):
                if v=='1':logo[y*2+1:y*2+3,i*16+x*3+1:i*16+x*3+4]=3
    for tile in logo.reshape(2,8,12,8).transpose(0,2,1,3).reshape(-1,64):bank.extend(pattern(tile))
    for k in range(8):
        tile=np.zeros((8,8),dtype=np.uint8)
        for y in range(8):
            for x in range(8):
                r=hypot(x-3,y-3)
                if r<.6+k*.4:tile[y,x]=3 if r<1.2 else 2 if r<2.1 else 1
                elif k in (3,6) and (x==3 or y==3):tile[y,x]=2
        bank.extend(pattern(tile))
    assert len(bank)==4096
    m=bytearray(assign[ids].tobytes())
    for y in range(8):
        for x in range(8):
            attr=0
            for j in range(4):
                xx=32*x+16*(j%2)+8-128;yy=32*y+16*(j//2)+8-120
                val=int(hypot(xx,yy)/21)%4
                if p in (0,7):val=3 if yy>=20 else (0 if hypot(xx,yy+17)<53 else 1 if yy>-32 else 2)
                if p==5:val=3 if yy>23 else 0 if abs(xx)<37 else 1+(abs(xx)//16)%2
                if p in (2,3):val=int(log2(max(abs(xx),abs(yy),4))*2.7)%4
                attr|=val<<(2*j)
            m.append(attr)
    return bank,m
colors=['071727 061626 011128 071627','01112c 021221 032324 04252c','021221 01212c 13232c 041424','031323 061626 011121 051525','041424 05252c 14232c 03122c','061627 041424 021221 01212c','011121 032324 051525 02212c','071727 061627 021122 071627']
pal=bytearray();chrdata=bytearray();maps=bytearray()
for p in range(8):
    bank,m=page(p);chrdata+=bank;maps+=m
    for row in colors[p].split():pal+=bytes([15])+bytes.fromhex(row)
for name,data in [('maps',maps),('song',song()),('palette',pal),('sin',bytes(round(127+117*sin(i*tau/256)) for i in range(256))),('period',b''.join(round(1789773/16/440*2**((69-max(33,i))/12)-1).to_bytes(2,'little') for i in range(128)))]:
    Path(name+'.bin').write_bytes(data)
Path('offsets.bin').write_bytes(bytes((i*53+7*(i//16))%256 for i in range(64)))
Path('positions.bin').write_bytes(bytes((i*37+i*i*4)%248 for i in range(64)))
# Perspective paths for the two traversal scenes, staggered in depth.
for name,fn,scale,origin in [('rx',cos,120,124),('ry',sin,90,116)]:
    Path(name+'.bin').write_bytes(bytes(round(origin+scale*fn((i//32+.5)*pi/4+.48*(i%32)/32)*((i%32+1)/32)**1.68) for i in range(256)))
subprocess.run([os.environ.get('DASM','dasm'),'demo.asm','-f3','-oprg.bin','-ssymbols'],check=True)
prg=Path('prg.bin').read_bytes()
assert len(prg)==16384 and len(chrdata)==32768
rom=b'NES\x1a'+bytes([1,4,0x30])+bytes(9)+prg+chrdata
Path('Syzygy.nes').write_bytes(rom)
print(len(rom),'bytes')
