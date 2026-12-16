"""Compile Metal render samples into Spectrum bitplanes, palettes and polar maps."""
from pathlib import Path
import numpy as np
from math import sin,cos,pi,hypot,atan2,log2
from struct import pack

def byte(a): return np.array(a,dtype='uint8').tobytes()
rng=np.random.default_rng(128)
# Cluster each 8x8 cell in color space against candidate ink/paper segments.
# The same low nibble selects different colors along a propagating wave.
def quant(rgb,pairs,kind):
    rgb = np.clip((rgb.astype(float)-38)*1.11,0,255)
    if kind in (0,7):
        rgb[:,:,1] *= 1.02
        rgb[:,:,2] *= .78
    if kind == 5: rgb[:,:,2]*=1.28
    if kind == 6:
        # Keep the facets visible against the glowing rim.
        rgb = np.maximum(0,(rgb-58)*1.32)
        rgb[:,:,1]*=1.08
    rgb=rgb.reshape(16,8,32,8,3).transpose(0,2,1,3,4)
    colors=np.array([[i>>1&1,i>>2&1,i&1] for i in range(8)])*222
    best=np.full((16,32),1e20)
    pic=np.zeros((16,32,8,8))
    cell=np.zeros((16,32),int)
    for i,(paper,ink) in enumerate(pairs):
        q=rgb-colors[paper]
        d=colors[ink]-colors[paper]
        f=(q@d/(d@d)).clip(0,1)
        err=(((q-f[...,None]*d)**2).sum(axis=-1)+f*(1-f)*3100).mean(axis=(-2,-1))
        ok=err<best
        best[ok]=err[ok]
        cell[ok]=i
        pic[ok]=f[ok]
    mat=np.array([[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]])/16+.03125
    bits=pic.transpose(0,2,1,3).reshape(128,256)>np.tile(mat,(32,64))*.75+rng.random((128,256))*.25
    yy,xx=np.mgrid[:16,:32]
    x=xx-15.5
    y=yy-5.5
    phase=-np.hypot(x,y)*1.38+np.sin(np.arctan2(y,x)*11)*1.4
    if kind==5: phase=-np.log2(1+np.hypot(x,y))*6+rng.random(x.shape)*3
    if kind==6: phase=np.arctan2(y-2,x)*5+np.hypot(x,y-2)*1.33
    if kind==7: phase=np.where(yy>=10,-yy*2.7+np.abs(x)*.56+rng.random(x.shape)*2,phase)
    table=[]
    for p in range(16):
        for i in range(16):
            if i>=len(pairs):
                table.append([70,71,71,71,71,71,71,71,71,71,71,71,71,71,71,70][p])
                continue
            paper,ink=pairs[i]
            bright=p<9
            if p==0 and ink in (2,4,5,6,3) and i>1:
                ink={2:6,3:7,4:5,5:7,6:7}[ink]
            if kind==5 and p in (1,2) and ink in (2,3): ink=5 if paper!=2 else 6
            if kind==6 and p in (1,2) and ink==5: ink=7
            if kind==7 and i>1 and p in (1,2) and paper==2: paper=0
            if kind==7 and p in (1,2) and ink==2: ink=6
            table.append(paper*8+ink+64*bright)
    return byte(np.packbits(bits,axis=1)),byte(cell+(np.rint(phase).astype(int)%16)*16),bytes(table)

def particles(scene):
    y,x=np.mgrid[-7.5:8,-15.5:16]
    r=np.hypot(x,y)
    a=np.arctan2(y,x)
    if scene==1:
        field=r*1.35+np.cos(a*4)*1.2
        palette=[71,71,70,70,6,6,71,69,69,5,5,69,69,71,71,70]
    else:
        field=a*12.7+r*3.1
        palette=[71,71,70,67,67,71,67,67,71,69,71,69,71,67,67,71]
    return byte((np.rint(field).astype(int)%16)*16+(r<2.1)),bytes(v for i in palette for v in [i,69 if scene==1 else 71]+[i]*14)

def ground(rgb,kind):
    # Etched half-frame above a mirror plane, with an emissive central star.
    x,y=np.meshgrid(np.arange(-128,128)+.5,np.arange(-64,0)+.5)
    r=np.hypot(x,y)
    a=np.arctan2(y,x)
    light=np.max(rgb[:64],axis=2)/255.
    if kind==1:
        density=.067*light**3
        density+=np.exp(-((r-17)/6)**2)*.33+(r<14)*.82
        for radius in (21,25,48,50,73,108):
            density+=np.exp(-((r-radius)/.53)**2)*(.61+.38*np.cos(a*39))
        density+=.62*((abs(x)%16<1)&(y> -2))
    else:
        density=.052*light**4+.75*np.exp(-r*r/58)
        for j in range(12):
            # Fine nested petals with a radial twist.
            shape=r-11*np.cos(5*a-r/12+j*.23)
            density+=np.exp(-((shape-(j*5+10))/.7)**2)*(.72-.04*j)
        density+=np.exp(-((r-12)/4)**2)*.21
    density+=.004
    return byte(np.packbits(rng.random(density.shape)<density,axis=1))


# 16 frames of depth for each of 16 surface normals and materials.
def tunnel(scene):
    cells=[]
    for j in range(16):
        for i in range(32):
            x,y=i-15.5,j-7.5
            if scene==2:
                side=.866*abs(x)+.5*abs(y)
                if side<abs(y):
                    r=abs(y)
                    tile=0 if y>0 else 1
                else:
                    r=side
                    tile=2+(x<0)+2*(y<0)
                ph=round(-2*r)
            else:
                u,v=(x,y) if abs(x)>=abs(y) else (y,x)
                r=abs(u)
                tile=6+4*(abs(y)>abs(x))+2*(u<0)+(int((v/r+1)*5)%3==1)
                if abs(x)==abs(y): tile=14+(x*y<0)
                ph=round(-7.6*log2(r+1))
            cells.append(tile+16*(ph%16))
    return bytes(cells)

def atlas():
    out=np.zeros((9,256),dtype='uint8')
    for p in range(16):
        for i in range(16):
            j=p*16+i
            color=([71,69,69,5,5,1,1,6,71,70,6,2,1,5,5,69] if i<6 else
                   [71,70,70,6,6,6,7,7,5,5,1,5,5,69,69,71])[p]
            if i>=6 and i%2 and p not in (0,1,15): color=5 if p>7 else 6
            out[8,j]=color
            for y in range(8):
                for x in range(8):
                    u,v=x-3.5,y-3.5
                    if i<6:
                        d=v*(1-2*i) if i<2 else (.866*u*(-1 if i%2 else 1)+.5*v*(-1 if i>3 else 1))
                        t=(4*p-d)%32
                        ink=t<2.6 or 5<t<6 or (9<t<11 and x in (2,3)) or (x==4 and 17<t<28)
                    elif i<14:
                        a,b=(x,y) if i<10 else (y,x)
                        if (i-6)%4>=2: a=7-a
                        q=(p*3-a)%48
                        ink=(q in (0,1,4,43) or b in (0,7) or
                             (8<=q<38 and (b in (1,6) or q%6==0 or (b%3 and q%6 in (2,3)))))
                        if i%2 and 8<=q<=37: ink=b in (0,7)
                    else:
                        q=(x if i==14 else 7-x)
                        ink=(y==q or (p%4==0 and (y in (0,7) or q in (0,7))) or abs(y-q)==3)
                    if ink: out[y,j]|=128>>x
    return out.tobytes()

def generate(raw):
    panels=np.frombuffer(raw,dtype='uint8').reshape(4,128,4,256,4,4).mean(axis=(2,4))[:,:,:,2::-1]
    warm=[(0,2),(0,1),(0,6),(0,7),(0,3),(1,2),(2,6),(2,7),(6,7),(3,6),(3,7),(1,6),(2,3),(1,7),(1,3)]
    ruby=[(0,2),(0,1),(0,3),(0,5),(0,6),(0,7),(1,3),(1,5),(2,3),(2,6),(2,7),(3,7),(3,6),(3,5),(1,7)]
    jade=[(0,1),(0,4),(0,5),(0,7),(0,6),(1,5),(4,5),(4,6),(5,7),(4,7),(1,6),(5,6),(1,4),(6,7),(1,7)]
    screens=b''
    fields=[b'']*8
    palettes=[bytes(256)]*8
    for i,(kind,colors) in enumerate([(0,warm),(5,ruby),(6,jade),(7,warm)]):
        screen,fields[kind],palettes[kind]=quant(panels[i],colors,kind)
        screens+=screen
    for i in (1,4): fields[i],palettes[i]=particles(i)
    for i in (2,3): fields[i]=tunnel(i)
    return screens+b''.join(fields)+b''.join(palettes)+atlas()

if __name__=='__main__':
    Path('art.bin').write_bytes(generate(Path('clean.raw').read_bytes()))
    a=np.fromfile('rings.raw',dtype='uint8').reshape(2,128,4,256,4,4).mean(axis=(2,4))[:,:,:,2::-1]
    Path('ground.bin').write_bytes(ground(a[0],1)+ground(a[1],4))
