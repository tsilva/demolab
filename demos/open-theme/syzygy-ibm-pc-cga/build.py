"""Generate phase fields, ordered CGA tiles and a PIT arrangement. Python 3.10+."""
import math,os,subprocess
from math import sin,cos,pi,hypot,atan2,log2,floor
from pathlib import Path
from random import Random
tau=pi*2
rng=Random(427)
def torus(t):return abs(t-round(t))
def static(n): return min(15,max(0,int(n)))
def wave(g,t):return 16*g+int(t*16)%16

# Fold the image on its centre line. The brass rings and apertures
# use an extra half turn on the opposite side.
def shade(i,x,y,j,k):
    r=hypot(x,y);a=atan2(y,x)
    dust=rng.random()
    if i in (0,7):
        y0=.15 if not i else .18
        d=hypot(x,y-y0);ang=atan2(y-y0,x)
        if y<-.115:
            dy=-y-.103
            if i:
                q=rng.random()+.4*sin(y*123)
                if x<.14+q*.17+dy*.12:
                    return wave(4,dy*4+q*.43+x*.2)
                if x<.58 and q>.71:return wave(7,y*6+q)
                return static(2 if q>.3 else 1)
            wall=.25+dy*1.1+.05*sin(41*dy)+.019*cos(112*dy)
            if x<dy*.26+.005:return wave(4,2*dy)
            if x<wall:return static(1 if dust>.2 else 2)
            ridge=abs(sin(x*13+2*cos(9*x+12*y)+27*y))
            return wave(5,2*x+3*y+.14*ridge) if ridge>.53 else static(2+4*ridge)
        if not i and x>.22 and y<.13*sin(x*10)+.14*x-.068+.012*sin(64*x):
            return static(2+2*sin(24*x+16*y)+2*dust)
        if d<.219:return 0
        if d<.248:return wave(1,ang*1.27)
        if d<.264:return 15
        rays=.5+.3*cos(31*ang)+.2*sin(68*ang)
        if d<.33+rays*.18:
            return wave(2 if d<.332 else 3,(d-.26)*2+rays*.25+ang*.35)
        if y<-.083:return static(8 if y<-.103 else 4)
        return wave(6,dust*83) if dust<.022 else static(1 if d<.52 else 0)
    if i==1:
        if r<.105:return wave(1,r*2+a/tau)
        for n in range(7):
            theta=.23+n*2.39
            u=x*cos(theta)+y*sin(theta);v=y*cos(theta)-x*sin(theta)
            h=.28+.38*(.5+.5*cos(1.73*n))
            rr=hypot(u,v/h)
            dist=abs(rr-(.22+.087*n))
            if dist<.036:
                return wave(2+n%4,atan2(v/h,u)*1.6+dist*5) if dist<.024 else static(9 if v>0 else 4)
        if abs(r-.135)<.012 or abs(r-.43)<.007:return 10
    if i==2:
        if r<.043:return 15
        f=a*3/pi
        edge=r*cos((f-round(f))*pi/3)
        z=-log2(edge)*1.57
        if torus(f+.5)<.027:return wave(1,z)
        if torus(f*6)<.09:return wave(3,z+.1)
        return wave(2 if int(f*6)%3 else 4,z+.08*sin(f*6.28))
    if i==3:
        s=max(abs(y),x)
        if s<.042:return 15
        u=min(abs(y),x)/s
        z=-log2(s)*1.72
        if torus(4.5*u)<.07 or u>.964:return wave(1,z)
        if torus(z)<.106:return wave(2,u+floor(z)*.21)
        if torus(13.5*u)<.125 or torus(3*z)<.115:return wave(5,z+.19)
        return wave(3,z+u*.16) if torus(u*4.5)>.32 else 0
    if i==4:
        q=hypot(.78*x,y)
        f=5*(a-pi/2)+4.2*q
        petal=.415+.145*cos(f)+.043*sin(2*f+.75)
        z=q/petal
        if q<.05:return 15
        if z<1.46:return wave(1+int(z*4),z*2.42+.2*sin(f))
    if i==5:
        if y<-.101:
            dy=-y-.065
            if x<dy*2:
                if torus(x/dy*2)<.046 or x>dy*1.91:return 11
                return wave(2,.42/dy)
            return wave(5,.42/dy+.21*x)
        if x<.235:
            if hypot(x,y-.05)<.201:return wave(1,y*6) if j%5!=1 else static(2)
            return static(3-5*y)
        z=-log2(x+.018)*2.65
        h=[.9,.43,.69,.32,1.04,.74][int(z)%6]*x
        if y+.062<h:
            if torus(z)<.047 or abs(h-y-.062)<.02:return 12
            if torus(5*z)<.25 and torus((y+.095)*6/x)<.21:return wave(3+int(z)%3,z*.31-y)
            return 1 if z%1<.66 else 3
        if dust>.03:return static(4-9*y)
    if i==6:
        if abs(r-.438)<.006 or abs(y)<.007 and x>.38:return wave(5,x*3)
        f=a*3/pi
        edge=r*cos((f-round(f))*pi/3)
        if edge<.341:
            u=x*cos(round(f)*pi/3)+y*sin(round(f)*pi/3)
            v=y*cos(round(f)*pi/3)-x*sin(round(f)*pi/3)
            z=max(abs(v)*1.7+.53*u,.33-u)
            if torus(f+.5)<.023 or edge>.329:return 14
            return wave(1+int(f+7)%5,z*8+.4*u)
    return wave(6,dust*97) if dust<.027 else 0

def maps():
    b=bytearray()
    for i in range(8):
        for j in range(80):
            for k in range(80):
                x=(79.5-k)/102;y=(39.5-j)/80
                b.append(shade(i,x,y,j,k)+(128 if k&1 else 0))
    return b

# A 4-bit colour expands to a pair of cyan/magenta/white 2x2 cells.
tiles=['0000','2000','1000','2002','1001','1200','2022','1101','2222','1111','2112','1221','2322','1311','3132','3333']
def table():
    data=bytearray()
    for row in (0,1):
        for reverse in (False,True):
            for i in range(256):
                n=row*2
                st=tiles[i>>4][n:n+2]+tiles[i%16][n:n+2]
                data.append(int(st[::-1] if reverse else st,4))
    return data
ramps=[
 [0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15],
 [15,14,13,9,9,7,11,10,8,8,12,12,14,15,15,15],
 [15,14,13,9,4,4,2,2,1,1,3,6,8,12,14,15],
 [1,1,2,4,7,9,13,4,2,0,0,0,1,1,1,1],
 [15,15,12,8,6,3,3,1,0,1,1,3,6,12,13,14],
 [1,3,8,3,1,0,1,3,1,0,2,4,2,1,0,0],
 [0,0,0,0,2,4,9,15,9,4,2,0,0,0,0,0],
 [0,1,2,1,0,0,0,1,1,3,6,3,1,1,1,1]]
# Key, bass and chord order, pulse pattern and hooks from the Mac score.
H=[[38,53,57,60,64],[34,53,57,62,65],[41,53,57,60,67],[36,52,55,60,62],[31,50,53,58,62],[33,52,55,57,61]]
F=[0,1,2,3,1,4,0,3,0,1,2,3,1,4,0,5,1,2,0,3,4,1,0,5,0,1,2,3,1,3,0,0]
A=[1,3,2,4,2,3,1,2,1,3,4,2,3,2,4,3]
P=[[81,79,77,76,74,72],[77,76,74,72,69,72],[81,84,86,84,81,79],[79,76,72,74,76,79]]
def music():
    buf=bytearray()
    for step in range(1024):
        beat=step//4;part=beat//32;i=step%32
        c=H[F[step//32]];j=step//32%4
        drums=48<=beat<62 or 64<=beat<126 or 160<=beat<223
        fast=part in (2,3,6)
        a=(step if fast else step//2)%16
        arp=c[A[a]]+(12 if beat>=16 else 0)
        bass=c[0]+(12 if (step%8==7 and drums) else 0)
        beatpos=[0,6,8,14,20,26]
        m=max(n for n,v in enumerate(beatpos) if v<=i)
        note=P[j][m]
        if j==3 and part in (3,5) and note==72:note=73
        if j==3 and part==7:note=74 if m else 77
        lead=note-12 if part>=3 else arp
        events=[bass,lead,arp,0]
        if not fast and step%2:events=[lead,lead,0,0]
        if drums and step%4==0:events=[65,49,35,27] if beat%2==0 else [85,58,79,44]
        if drums and step%4==2:events=[94,bass,arp,0]
        if part in (1,2,4,5) and beat%32>=30:events=[72,47,83,40]
        if beat<8:events=[bass,bass,c[1+(i//4)%4],0] if step%2==0 else [0]*4
        if beat>=248:events=[lead,lead,0,0] if beat<252 and not step%2 else [38,0,0,0] if beat<254 and i%4==0 else [0]*4
        buf.extend(events)
    return buf
# Six letters at a seven-cell pitch in forty bytes.
def logo():
    shapes=[[15,16,16,14,1,1,30],[17,17,10,4,4,4,4],[31,1,2,4,8,16,31],[14,17,16,23,17,17,14]]
    rows=bytearray()
    for y in range(7):
        for ch in [0,1,2,1,3,1]:
            if len(rows)%40:rows.extend([0,0])
            rows.extend([255,221,255,119,85,221,170][y] if shapes[ch][y]&(16>>i) else 0 for i in range(5))
    return rows
Path('sine.bin').write_bytes(bytes(round(16+16*sin(tau*i/256)) for i in range(256)))
Path('fields.bin').write_bytes(maps())
Path('tiles.bin').write_bytes(table())
Path('tune.bin').write_bytes(music())
Path('logo.bin').write_bytes(logo())
Path('colors.bin').write_bytes(bytes(x for row in ramps for x in row*2))
Path('pit.bin').write_bytes(b''.join((round(1193182/440*2**((69-i)/12)) if i>=15 else 0).to_bytes(2,'little') for i in range(128)))
subprocess.run([os.environ.get('NASM','nasm'),'-f','bin','demo.asm','-o','SYZYGY.COM'],check=True)
size=Path('SYZYGY.COM').stat().st_size
assert size<64512
print(size,'bytes')
