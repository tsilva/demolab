"""Stroke alphabet based on the segment and arc construction in world.metal."""
from math import hypot

def stroke(x,y,x1,y1,x2,y2):
    a=x2-x1;b=y2-y1
    t=max(0,min(1,((x-x1)*a+(y-y1)*b)/(a*a+b*b)))
    return hypot(x-x1-t*a,y-y1-t*b)

def ink(ch,x,y):
    if ch=='Y': return min(stroke(abs(x),y,5,6,0,0),stroke(x,y,0,0,0,-6))
    if ch=='Z': return min(stroke(x,abs(y),-5,6,5,6),stroke(x,y,-5,-6,5,6))
    if ch=='G': return min(abs(hypot(x,y)-6) if x<=0 or y<=0 else hypot(x,y-6),stroke(x,y,0,0,6,0))
    if y<0:x,y=-x,-y
    return min(stroke(x,y,5,6,-2,6),stroke(x,y,-2,0,2,0),abs(hypot(x+2,y-3)-3) if x<-2 else 99)

def logo():
    out=bytearray()
    for y in range(16):
        n=0
        for x in range(128):
            on=any(ink(ch,x-63.5-(j-2.5)*19,7.5-y)<.92 for j,ch in enumerate('SYZYGY'))
            n=n*2+int(on)
        out+=n.to_bytes(16,'big')
    return out
