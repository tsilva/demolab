"""Generate signed beam paths for the 6809 and revoice score.h for AY-3-8912."""
from math import *
from pathlib import Path
import os,subprocess
harmony=[[38,53,57,60,64],[34,53,57,62,65],[41,53,57,60,67],[36,52,55,60,62],[31,50,53,58,62],[33,52,55,57,61]]
form=[0,1,2,3,1,4,0,3,0,1,2,3,1,4,0,5,1,2,0,3,4,1,0,5,0,1,2,3,1,3,0,0]
arp=[1,3,2,4,2,3,1,2,1,3,4,2,3,2,4,3]
phrase=[[81,79,77,76,74,72],[77,76,74,72,69,72],[81,84,86,84,81,79],[79,76,72,74,76,79]]

def music():
    buf=bytearray()
    for s in range(1024):
        b=s//4;part=b//32;j=b//8%4;pos=s%32;c=harmony[form[s//32]]
        fast=part in (2,3,6)
        k=(s if fast else s//2)%16
        bell=c[arp[k]]+12+12*(k==6)
        if b<16:bell=c[1+(s//4)%4] if not s%4 else 0
        if b>=248 or (b>=16 and part in (0,4,7) and k%3):bell=0
        if not fast and s%2:bell=0
        m=sum(pos>=v for v in [6,8,14,20,26])
        lead=phrase[j][m]
        if part in (3,5) and j==3 and lead==72:lead=73
        if part==7 and j==3:lead=77 if m==0 else 74
        if part<3:lead=c[1+pos//8]
        elif part in (4,7):lead-=12
        if part==7 and j==3 and m>1:lead=0
        drums=48<=b<62 or 64<=b<126 or 160<=b<223
        snare=drums and (s%4==2 or s%8==4)
        if part in (1,2,4,5) and b%32>=28:snare=True
        bass=c[0]+12*(drums and s%8==7)
        buf.extend([lead,bell+128*snare,bass if b<254 else 0])
    return buf
def word(x):return x.to_bytes(2,'big')
def polar(r,a,x=0,y=0):return (x+r*cos(a),y+r*sin(a))
def path(n,fn):return [fn(i*tau/n) for i in range(n+1)]
def ellipse(rx,ry,a=0,x=0,y=0,n=16):
    return path(n,lambda t:(x+rx*cos(t)*cos(a)-ry*sin(t)*sin(a),y+rx*cos(t)*sin(a)+ry*sin(t)*cos(a)))
def line(bright,points,lift=False):
    v=[(round(x),round(y)) for x,y in points]
    assert 0<bright<128 and len(v)>1
    data=[bright+128*lift,len(v)-2,v[0][1],v[0][0]]
    for (x,y),(xx,yy) in zip(v,v[1:]):
        if abs(yy-y)>127 or abs(xx-x)>127:
            u=(x+xx)//2;w=(y+yy)//2;data.extend((w-y,u-x));data[1]+=1;x,y=u,w
        data.extend((yy-y,xx-x))
    assert all(-128<=k<=127 for k in data[2:]),data
    return bytes(k%256 for k in data)
def title():
    letters=[[(5,7),(0,7),(0,4),(5,3),(5,0),(0,0)],[(0,7),(2.5,4),(5,7),(2.5,4),(2.5,0)],[(0,7),(5,7),(0,0),(5,0)],[(5,7),(0,7),(0,0),(5,0),(5,3),(3,3)]]
    return b''.join(line(126,[((i*7-20+x)*4,y*4-121) for x,y in letters[j]]) for i,j in enumerate([0,1,2,1,3,1]))+b'\0'
def drawing(scene,f,total):
    t=f/total;a=t*tau
    data=bytearray()
    def pen(*args):data.extend(line(*args))
    if scene in (0,7):
        # The 6809 displaces these first two contours over 15 seconds.
        pen(126,ellipse(40,40,n=24),True)
        pen(68,[polar((45+3*sin(i*1.77+a) if i%2==0 else 55+8*sin(i*2.39+a)),tau*i/28) for i in range(29)],True)
        if not scene:
            for d in (-1,1):
                pen(99,[(d*x,y) for x,y in [(112,16),(91,-6),(78,5),(41,-24),(7,-32),(33,-48),(68,-78)]])
                pen(51,[(d*x,y) for x,y in [(112,-15),(74,-27),(62,-26),(41,-33),(83,-58),(113,-74)]])
            pen(112,[(0,-33),(4*sin(a),-47),(-12,-63),(14,-74),(0,-80)])
        else:
            pen(80,[(-112,-33),(0,-33),(112,-33)])
            for j in range(9):
                k=(j+t)/9;y=-35-43*k*k
                w=24+sin(5*j+a)*12+21*k
                pen(44+int((1-k)*56),[(-w,y),(0,y+3*cos(j+a)),(w,y)])
    if scene==1:
        # Keep the southern band clear for the lettering.
        for j in range(7):
            x=[-94,82,-66,73,-106,103,-88][j]
            y=[93,104,121,81,48,59,68][j]
            pen(65+int(48*sin(a+1.9*j)),[(x,y),(x+1,y+2)])
    if scene==1:
        for i in range(4):
            q=a+i*pi/4
            pen([122,63,109,78][i],ellipse(95-i*11,9+30*(1+sin(q*2))*.5,q*.5+i*.67,n=16))
        pen(120,ellipse(13,13,n=10))
        pen(92,ellipse(6,6,x=80*cos(a),y=80*sin(a),n=6))
    if scene==2:
        for j in range(8):
            k=(j+t)/8
            radius=6*18**k
            pen(46+j*11,path(6,lambda u:polar(radius,u+.72*k+.1*sin(a),14*cos(a)*(1-k),10*sin(a)*(1-k))))
        for j in range(6):
            pen(55,[polar(6+100*(k/4)**2,j*pi/3+.72*k/4+.1*sin(a),14*cos(a)*(1-k/4),10*sin(a)*(1-k/4)) for k in range(5)])
    if scene==3:
        for j in range(6):
            r=6*16**((j+t)/6)
            pen(55+j*13,[(x*r,y*r) for x,y in [(-1,-1),(-1,.7),(-.7,1),(.7,1),(1,.7),(1,-1),(-1,-1)]])
        for x,y in [(-1,-1),(-1,.7),(-.7,1),(.7,1),(1,.7),(1,-1),(-.4,-1),(.4,-1)]:
            pen(82,[(x*4,y*4),(x*110,y*110)])
        for k in (-1,1):
            pen(114,[(k*62,-28),(k*62,28),(k*82,48),(k*82,-48),(k*62,-28)])
    if scene==4:
        for j in range(3):
            pen(126-j*30,path(28,lambda u:polar((73-18*j)+(24-5*j)*cos(7*u+a+j*.86),u+.16*sin(a+3*u+.6*j))))
    if scene==5:
        pen(118,ellipse(31,31,y=28,n=16))
        for d in (-1,1):
            pts=[(d*26,-19)]
            for j in range(4):
                x=26+20*j;h=[20,49,32,89][j]+6*sin(a+j)
                pts.extend([(d*x,h),(d*(x+18),h),(d*(x+18),-19)])
            pen(91,pts)
            pen(62,[(d*108,-19),(0,-19),(d*45,-112)])
            pen(102,[(d*19,-19),(d*109,-89)])
        for j in range(6):
            k=(j+t)/6
            pen(48+12*j,[(-105,-20-99*k*k),(0,-20-99*k*k),(105,-20-99*k*k)])
    if scene==6:
        pen(112,ellipse(92,92,n=6,a=a/6))
        for j in range(6):
            u=(j+t)*pi/3
            pts=[(0,0),(37,3),(80,0),(59,26),(39,7),(27,27),(59,26),(80,0),(40,-16),(37,3)]
            pen(60+int(30*(1+cos(u*3+a/2))),[(x*cos(u)-y*sin(u),x*sin(u)+y*cos(u)) for x,y in pts])
        pen(122,ellipse(14,14,n=6,a=-a/3))
    return data+b'\0'
data=bytearray();index=bytearray()
for p in range(8):
    size=len(data)
    for i in range(16):
        index+=word(len(data))
        data+=drawing(p,i,16)
    print(p,len(data)-size)
for name,buf in [('paths',data),('index',index),('title',title()),('music',music()),('period',b''.join(word(round(1500000/16/440*2**((69-max(24,i))/12))) for i in range(128))),('scale',bytes(round(117+8*sin(i*tau/256)) for i in range(256)))]:
    Path(name+'.bin').write_bytes(buf)
subprocess.run([os.environ.get('LWASM','lwasm'),'-f','raw','-o','Syzygy.vec','demo.asm'],check=True)
size=Path('Syzygy.vec').stat().st_size
assert size<=32768
print(size,'bytes')
