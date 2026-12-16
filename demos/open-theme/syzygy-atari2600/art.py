"""Generate playfield scanline dictionaries from the eight functions in world.metal.
Coordinates use a 2:1 stage, with a folded 20-cell half-field. The right
side can use a separate phase or an independent glyph mask.
"""
from math import *
from collections import Counter

GLYPH={'S':[15,16,16,14,1,1,30],'Y':[17,17,10,4,4,4,4],
       'Z':[31,1,2,4,8,16,31],'G':[14,17,16,23,17,17,14]}
def word(y):
    bits='00'+'0'.join(f'{GLYPH[ch][y]:05b}' for ch in 'SYZYGY')+'000'
    return int(bits[:20],2),int(bits[20:],2)
def fract(x):return x-floor(x)
def line(x):return abs(x-round(x))
def hit(a,b,w):return abs(a-b)<w
def mask(i,x,y,j,k,u):
    t=tau*k/32
    r=hypot(x,y);a=atan2(y,x)
    if i==0:
        end=k>=16
        b=k%16
        if end and b>=11:return False
        cy=.24-.021*b if end else -.095+.30*min(1,b/10)
        sz=.204+.007*min(11,b)
        if end:sz=.28-.007*b
        d=hypot(x,y-cy)-sz
        ray=sin(21*atan2(y-cy,x)+1.9*t)+.48*cos(35*atan2(y-cy,x)-t)
        if y<-.10:
            if end:
                w=.52-.72*abs(y)+.1*sin(33*y+t*5)
                return x<max(.04,w) and line(y*14+cos(14*x)*.09-t*.5)<.29
            wall=.31+abs(y)*1.12+.05*cos(y*37+t)
            return x<.045 or (.3<x<wall and line(5*x+9*y+t*.45)<.23) or hit(wall,x,.045)
        return (0<=d<.055+.06*max(0,ray) or (.035<d<.23 and ray>1.16)
                or (d>.025 and y<-.057) or (d>.2 and (j*17+u*7+k//3)%113==0))
    if i==1:
        if r<.105:return True
        if hit(r,.148,.014) or hit(r,.434,.009):return True
        for n in range(3):
            p=n*pi/3+.52*sin(t+n*1.5)
            v=x*cos(p)+y*sin(p);w=y*cos(p)-x*sin(p)
            h=.06+.16*(.5+.5*cos(t*2+n))
            if abs(hypot(v/.69,w/h)-1)<.015+.011/h:return True
        return False
    if i==2:
        # Successive hexagonal apertures in reciprocal depth.
        edge=max(abs(y),.866*x+.5*abs(y))
        depth=3*log2(edge+.035)-k/8
        return line(depth*.5)<.107 or (line(a*3/pi+.5)<.028 and fract(depth)>.25)
    if i==3:
        # Perspective sponge with a cascade of window cutouts.
        s=max(x,abs(y))
        b=min(x,abs(y))/(s+.001)
        z=log2(.04+s)*1.7-k/16
        return (line(z)<.08 or hit(b,1,.045) or
               (.17<fract(z)<.82 and (line(4.5*b)<.13 or line(z*4)<.105)))
    if i==4:
        petal=.54+.28*cos(5*a+4*r-2*t)+.04*sin(8*a+t)
        q=hypot(x*.72,y)
        return q<.078 or any(abs(q-scale*petal)<.021 for scale in (.29,.48,.68,.85))
    if i==5:
        if y<-.09:
            s=-y-.05
            return hit(x,s*1.5,.034) or hit(x,s*1.94,.04) or (x<s*1.85 and line(.46/(s+.055)+k/8)<.105)
        if x<.23:
            return hypot(x,y-.07)<.188 and (j+k//4)%4!=1
        z=-log2(x+.035)*2.6+k/8
        h=(.24+.13*cos(floor(z)*pi/2))*x*2.7
        return y<h and (line(z)<.15 or line((y+.05)/(x+.05)*5)<.10 or
                         (line(z*4)<.099 and fract(y*24)>.41) or y>=h-.024)
    if i==6:
        if hit(r,.403+.036*sin(t),.016) or abs(y)<.009 and x>.39:return True
        if r>.37:return False
        q=a+.4*sin(t)+r*2
        facet=cos(q*6+t*2)
        return r<.066 or abs(r-(.242+.068*facet))<.021 or line(r*7+facet*.43-t/pi)<.15 or line(q*3/pi)<.045

palettes=[(0x20,0x30,0x10),(0x90,0xa0,0x10),(0x80,0xa0,0x20),
          (0x90,0x70,0xb0),(0x50,0x60,0x90),(0x40,0x30,0x80),(0xb0,0xa0,0xd0)]
def colors(i):
    a,b,c=palettes[i]
    out=[]
    for j in range(256):
        t=tau*j/32
        hue=[a,b,a,c][j//16%4]
        l=round(4.7+1.55*sin(t)+.82*cos(t*3))
        out.append(hue+2*min(7,l))
    return bytes(out)
def reg(p):
    def rev(x,n):
        return int(f'{x&((1<<n)-1):0{n}b}'[::-1],2)
    return rev(p>>16,4)<<4,(p>>8)&255,rev(p,8)
def reflect(p):return int(f'{p:020b}'[::-1],2)
def bank(i):
    samples=[]
    for k in range(32):
        rows=[]
        for j in range(64):
            y=(31.5-j)/64
            bits=sum(1<<u for u in range(20) if mask(i,(u+.5)/20,y,j,k,u))
            rows.append(bits)
        samples.append(rows)
    freq=Counter(m for frame in samples for m in frame)
    n=118 if i==0 else 128
    # Keep common lines, then add representatives of the largest remaining errors.
    choices=[m for m,f in freq.most_common(n//3)]
    def error(a,b):
        return (a^b).bit_count()*3+abs(a.bit_count()-b.bit_count())
    candidates={m:min(error(m,x) for x in choices) for m in freq}
    while len(choices)<n:
        v=max(candidates,key=lambda m: candidates[m]*(freq[m]**.38))
        choices.append(v)
        for m in candidates:candidates[m]=min(candidates[m],error(m,v))
    ids={m:min(range(n),key=lambda j:error(m,choices[j])) for m in freq}
    pats=[(p,reflect(p)) for p in choices]
    if i==0:
        pats+=[(0,0)]+[word(j) for j in range(7)]+[(0,0)]*2
    indices=bytearray()
    for k,frame in enumerate(samples):
        idx=[ids[m] for m in frame]
        if i==0 and (4<=k<14 or k>=24):
            y=40 if k<16 else 23
            idx[y:y+18]=[i for i in range(118,127) for _ in range(2)]
        # Row 63 is primed before entry. The final speculative lookup reads 0.
        indices.extend(idx[:0:-1]+[idx[0]])
    a,b,c=palettes[i]
    back=[];mid=[];dark=[]
    for j,(p,_) in enumerate(pats):
        count=p.bit_count()
        h=a if count<6 else b if count<12 else c
        sky=0 if i in (0,1,4,6) else (0x82 if i==5 else b)
        back.append(sky)
        mid.append(h+12 if count<=9 else b+8)
        dark.append(h+6)
        if i==0 and j>=118:mid[-1]=14;dark[-1]=10
    pat=[reg(u) for u,v in pats]+[reg(v) for u,v in pats]
    graphics=indices+b''.join(bytes(col) for col in zip(*pat))+bytes(back+mid)+colors(i)+bytes(dark)+bytes(128)
    assert len(graphics)==3584
    return graphics
