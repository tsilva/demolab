"""Decode 48K screen RAM captures and integrate the exact port FE pulse train."""
import numpy as np
from pathlib import Path
import sys, wave
F=69888
y=np.arange(192)
row=((y&192)<<5)+((y&7)<<8)+((y&56)<<2)
pal=np.array([[int(bool(i&b))*(255 if i&64 else 202) for b in (2,4,1)] for i in range(128)],dtype='uint8')
def decode(raw):
    attrs=raw[6144:].reshape(24,32).repeat(8,0).repeat(8,1)
    bits=np.unpackbits(raw[row[:,None]+np.arange(32)],axis=1)
    return pal[(attrs&64)+np.where(bits,attrs&7,(attrs>>3)&7)]
def samples(path='edges.u32'):
    edges=np.fromfile(path,dtype='<u4').astype(np.int64)-F
    edges=edges[edges>=0]
    sr=44100
    t=np.arange(round(sr*6010*F/3500000)+1,dtype=float)*3500000/sr
    # Area of the pulse train between adjacent PCM sample boundaries.
    ticks=np.r_[0,edges]
    area=np.cumsum(np.r_[0,np.diff(ticks)*(np.arange(len(edges))%2)])
    i=np.searchsorted(ticks,t,side='right')-1
    v=np.diff(area[i]+(i%2)*(t-ticks[i]))*sr/3500000
    with wave.open('beeper.wav','wb') as out:
        out.setparams((1,2,sr,0,'NONE',''))
        out.writeframes(np.int16((v-.5)*45000).tobytes())
def main():
    raw=np.memmap('frames.scr',dtype=np.uint8,mode='r').reshape(-1,6912)
    if 'video' in sys.argv:
        for f in raw:sys.stdout.buffer.write(decode(f).tobytes())
    else:
        ids=[int(n) for n in sys.argv[1:]] or [420,861,1780,2467,3400,4111,4694,5550]
        pictures=[decode(raw[i])[32:160] for i in ids]
        out=np.vstack([np.hstack([np.pad(im,((2,2),(2,2),(0,0))) for im in pictures[j:j+4]]) for j in range(0,len(ids),4)])
        with open('sheet.ppm','wb') as f:
            f.write(('P6\n%d %d\n255\n'%(out.shape[1],out.shape[0])).encode());f.write(out.tobytes())
        samples()
if __name__=='__main__':main()
