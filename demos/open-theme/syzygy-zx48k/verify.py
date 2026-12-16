"""Run the actual tape-loaded code in a contention-aware Spectrum 48K simulator."""
import sys, re
from pathlib import Path
from array import array
from collections import defaultdict
from contextlib import nullcontext
from skoolkit import CCMIOSimulator
from skoolkit.snapshot import Snapshot
from skoolkit.simutils import from_snapshot, PC,T,SP,IYh,IYl,I,IM,IFF,xH,xL
from skoolkit.pagingtracer import PagingTracer

sym={s:int(h,16) for s,h in re.findall(r'(\w+):\s+equ \$(\w+)',Path('symbols.txt').read_text())}
F=69888
class Ports(PagingTracer):
    def __init__(self):
        self.edges=array('I')
        self.pulses=array('I')
        self.spk=0
        self.space=False
        self.border=0
    def read_port(self,r,p):
        return 254 if self.space and p==0x7ffe else 255
    def write_port(self,r,p,v,offset=0):
        assert p&255==254 and v in (0,16), (p,v)
        self.pulses.append(r[T])
        if v!=self.spk:
            self.spk=v
            self.edges.append(r[T])

def boot():
    snap=Snapshot.get('Syzygy.z80')
    assert snap.pc==sym['start']
    s=from_snapshot(CCMIOSimulator,snap)
    port=Ports()
    s.set_tracer(port)
    return s,port
def go(s,stop,limit=F*3):
    r=s.registers
    c,n=s.trace(r[PC],stop,0,r[T]+limit,1,None,None,None,None,None)
    if c!=3: raise RuntimeError((hex(r[PC]),r[T],n,c,hex(stop),hex(r[SP])))

def play(escape=False):
    s,p=boot()
    m=s.memory
    r=s.registers
    def byte(name):return m[sym[name]]
    def word(name):return byte(name)+256*m[sym[name]+1]
    code=Path('show.bin').read_bytes()
    assert m[0x6000:0x6000+len(code)]==code
    back=m[r[SP]]+256*m[r[SP]+1]
    stack=r[SP]
    def saved():return tuple(r[k] for k in (IYh,IYl,xH,xL,I,IM,IFF))
    registers=saved()
    go(s,sym['sync'],F*10)
    origin=(r[T]//F+1)*F
    stats=defaultdict(list)
    cuts=[]
    changes=[0]*8
    prev=None
    with open('frames.scr','wb') if not escape else nullcontext() as out:
        for i in range(6010):
            go(s,sym['frame'])
            start=r[T]
            assert 0<=start-origin-i*F<100,(i,start,origin)
            if escape and i==12:
                p.space=True
                go(s,back)
                break
            scene=byte('scene')
            wipe=byte('loadleft')
            category=('wipe'+str(wipe) if wipe else str(scene))
            if wipe==4: cuts.append((i,scene))
            idx=len(p.pulses)
            go(s,sym['sync'] if i<6009 else back)
            cycles=r[T]-start
            assert cycles<F-68 and len(p.pulses)-idx>=256,(i,cycles)
            stats[category].append(cycles)
            frame=m[16384:23296]
            if not wipe and frame!=prev:changes[scene]+=1
            prev=frame
            if not escape:out.write(frame)
    assert r[PC]==back and r[SP]==stack+2 and saved()==registers and not p.spk,(r[PC],r[SP],saved(),registers)
    if escape:
        print('Space returned to ROM at',hex(back))
        return
    assert word('row')==1024
    assert [scene for _,scene in cuts]==[0,1,2,3,4,5,6,2,3,1,5,2,4,3,1,6,7]
    assert min(changes)>200 and len(p.edges)>250000
    print('frames',i+1,'elapsed',(r[T]-origin)/3500000,'cuts',cuts)
    print('changed frames per scene',changes,'peak cycles',max(map(max,stats.values())))
    print('edges',len(p.edges),'last PC',hex(r[PC]),'SP',hex(r[SP]))
    edges=array('I',(v-origin+F for v in p.edges))
    if sys.byteorder!='little':edges.byteswap()
    with open('edges.u32','wb') as f:edges.tofile(f)

if __name__=='__main__':
    play(True)
    play()
