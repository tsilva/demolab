from math import *
with open('tables.h','w') as f:
 def array(name,data,typ='short'):
    print('static const',typ,name+'[]={',','.join(map(str,data)),'};',file=f)
 array('sintab',[round(1024*sin(tau*i/1024)) for i in range(1024)])
 array('pitch',[round(4096*112*440*2**((n-69)/12)/44100) for n in range(96)],'unsigned short')
 # Filter-zero SPU ADPCM. Each block contains 28 signed nibbles.
 from random import Random
 rand=Random(417)
 bank=[]
 def sample(wave,loop):
    off=0x200+len(bank)//8
    for i in range(0,len(wave),28):
        block=wave[i:i+28]
        peak=max(abs(x) for x in block)
        sh=max(0,min(12,int(log2(7/max(.0001,peak*26800)))))
        flag=(6 if i==0 else 2) if loop else 0
        if i+28==len(wave):flag=3 if loop else 1
        bank.extend([sh,flag])
        q=[min(7,max(-7,round(x*26800/2**(12-sh))))&15 for x in block]
        bank.extend(a+b*16 for a,b in zip(q[::2],q[1::2]))
    return off
 waves=[lambda x:.83*sin(x)+.16*sin(x*2)+.07*sin(3*x),
        lambda x:.63*sin(x)+.18*sin(2*x)+.13*sin(3*x)+.09*sin(4*x)+.09*sin(5*x),
        lambda x:.7*sin(x+.36*sin(2*x))+.18*sin(4*x),
        lambda x:.57*sin(x)+.23*sin(2*x)+.12*sin(3*x)+.11*sin(5*x)+.058*sin(6*x)]
 addr=[sample([fn(tau*i/112) for i in range(112)],True) for fn in waves]
 for kind,L in enumerate([178,120,54,94]):
    w=[];last=0
    for i in range(L*28):
        t=i/11025
        noise=rand.uniform(-1,1)
        if kind==0:v=1.28*sin(tau*(49*t+2.6*(1-exp(-65*t))+.24*(1-exp(-520*t))))*exp(-7*t)
        if kind==1:v=(sin(tau*(176*t+.55*(1-exp(-190*t))))*exp(-29*t)+noise*.81*exp(-13*t))
        if kind==2:v=(noise-last)*.66*exp(-42*t)
        if kind==3:v=.6*(noise-last)
        last=noise;w.append(v)
    addr.append(sample(w,kind==3))
 bank.extend([0]*(-len(bank)%64))
 array('sampleAddress',addr,'unsigned short')
 array('sound',[a+256*b for a,b in zip(bank[::2],bank[1::2])],'unsigned short')
