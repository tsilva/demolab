#include <math.h>
#include <stdint.h>
#include <stdlib.h>

enum { rate=48000, frames=80*rate };
static const float tau=6.28318530718f, beatSeconds=5.f/12.f;
static uint32_t randomState=0x9fe5ba13;
static inline float noise(void) {
    randomState^=randomState<<13;
    randomState^=randomState>>17;
    randomState^=randomState<<5;
    return (int32_t)randomState*(1.f/2147483648.f);
}
static inline float hz(int midi) { return 440.f*exp2f((midi-69)/12.f); }
static inline int at(float beat) { return (int)lrintf(beat*beatSeconds*rate); }
static inline void add(float *s,int i,float l,float r) {
    if((unsigned)i<frames) { s[2*i]+=l; s[2*i+1]+=r; }
}
extern void master(float *s,unsigned samples,float gain);

static void wire(float *s,float beat,int note,float level,float pan) {
    float a[512],b[512],f=hz(note);
    float da=rate/f-.50f, db=rate/(f*2.003f)-.48f;
    int na=(int)da,nb=(int)db;
    float fa=da-na,fb=db-nb,prevA=0.,prevB=0.,excite=0.;
    for(int i=0;i<=na;i++) {
        excite=.42f*excite+.58f*noise(); a[i]=excite;
        if(i<=nb) b[i]=.53f*excite+.47f*noise();
    }
    int start=at(beat),ea=at(.745f),eb=at(1.235f),ia=0,ib=0;
    float left=.76f-.29f*pan,right=.76f+.29f*pan,body=0.;
    float decay=1.;
    for(int i=0;i<rate*1.6f;i++) {
        int xa=ia==na?0:ia+1,xb=ib==nb?0:ib+1;
        float va=a[ia]*fa+a[xa]*(1.-fa),vb=b[ib]*fb+b[xb]*(1.-fb);
        b[ib]=(.56f*vb+.44f*prevB)*.9945f;
        a[ia]=(.53f*va+.47f*prevA)*.9977f;
        body=.970f*body+.030f*va;
        float v=(va*.69f+vb*.31f+body*.24f)*level*decay*fminf(i*.011f,1.);
        add(s,start+i,v*left,v*right);
        add(s,start+i+ea,v*.11f,v*.24f);
        add(s,start+i+eb,v*.16f,v*.066f);
        ia=xa; ib=xb; prevA=va; prevB=vb; decay*=.999934f;
    }
}
static void pad(float *s,float beat,int note,float level,float pan) {
    float f=hz(note),a=0.,b=.33f,c=.16f,filterL=0.,filterR=0.;
    float speed=f/rate, detune=.003f+.002f*pan;
    int start=at(beat),count=at(5.5f);
    for(int i=0;i<count && start+i<frames;i++) {
        float t=(float)i/count, fade=fminf(t*6.,1.)*fminf((1.f-t)*3.2f,1.);
        float m=sinf(t*tau*.68f+pan*1.9f);
        float av=4.*fabsf(a-.5f)-1.,bv=4.*fabsf(b-.5f)-1.,cv=4.*fabsf(c-.5f)-1.;
        filterL+=(av*.71f+bv*.17f+cv*.12f-filterL)*(.021f+.008f*m);
        filterR+=(av*.19f+bv*.65f+cv*.16f-filterR)*(.019f+.008f*m);
        float v=level*fade*fade;
        add(s,start+i,filterL*v*(.75f-.21f*pan),filterR*v*(.75f+.21f*pan));
        a+=speed; b+=speed*(1.+detune); c+=speed*(2.-detune);
        a-=a>=1.; b-=b>=1.; c-=c>=1.;
    }
}
static void bass(float *s,float beat,int note,float duration,float gain,int slide) {
    int start=at(beat),count=at(duration);
    float f=hz(note),phase=0.,upper=.13f,low=0.,env=1.;
    for(int i=0;i<count;i++) {
        float t=(float)i/rate;
        float speed=f*(1.f+slide*.063f*expf(-t*16.f))/rate;
        phase+=speed; phase-=phase>=1.;
        upper+=speed*2.008f; upper-=upper>=1.;
        float sub=sinf(tau*phase);
        float square=phase<.41f?1.:-1.;
        float second=4.f*fabsf(upper-.5f)-1.;
        float drive=env*(1.16f+.57f*sinf(t*30.f+beat))+.18f;
        low+=(square*.64f+second*.36f-low)*(.026f+env*.082f);
        float v=(sub*.77f+low*drive*.37f)*gain*fminf(i*.018f,1.f)*fminf((count-i)*.00072f,1.f);
        add(s,start+i,v,v*.96f+second*gain*.032f*env);
        env*=.99979f;
    }
}
enum { kick,snare,closed,openhat,rim,crash,reverse,tom };
static void percussion(float *s,float beat,int kind,float gain,float pan) {
    float len[]={.34f,.27f,.069f,.26f,.125f,.86f,.38f,.25f};
    float tail[]={15.f,23.f,72.f,20.f,40.f,5.f,8.f,16.f};
    int start=at(beat),count=(int)(len[kind]*rate);
    float e=1.,de=expf(-tail[kind]/rate),lp=0.,hp=0.;
    float kickSweep=1.,kd=expf(-53.f/rate),phase=0.;
    float brush=expf(-146.f/rate),fast=1.,l=.81f-.24f*pan,r=.81f+.24f*pan;
    for(int i=0;i<count;i++) {
        float t=(float)i/rate,n=noise();
        lp+=.15f*(n-lp); hp+=.59f*(n-hp);
        float hi=n-hp,v;
        switch(kind) {
            case kick:
                phase+=tau*(48.f+115.f*kickSweep)/rate;
                v=sinf(phase)*e+.128f*(n-lp)*fast+.21f*sinf(phase*2.)*fast;
                break;
            case snare: {
                float claps=fast+(.39f*expf(-fmaxf(t-.012f,0.)*229.f))*(float)(t>.012f);
                v=((n-lp*.62f)*.76f+lp*.66f)*e+hi*claps*.52f
                  +(sinf(t*tau*182.f)+sinf(t*tau*336.f)*.21f)*fast*.57f;
                break;
            }
            case rim:
                v=(sinf(t*tau*837.f)*.34f+sinf(t*tau*1302.f)*.22f+(n-lp)*.56f)*e;
                break;
            case tom:
                phase+=tau*(84.f+55.f*kickSweep)/rate;
                v=sinf(phase)*e+sinf(phase*1.39f)*fast*.29f+hi*fast*.4f;
                break;
            case reverse: {
                float up=(float)i/count;
                v=(hi*.8f+lp*.70f)*up*up*up*sinf(up*7.7f*tau);
                break;
            }
            default:
                v=(hi*.86f+(n-lp)*.35f+sinf(t*tau*(kind==crash?2387.f:7622.f))*.084f)*e;
                break;
        }
        v*=gain*fminf(i*.112f,1.f)*fminf((count-i)*.0019f,1.f);
        add(s,start+i,v*l,v*r);
        if(kind==snare||kind==rim) add(s,start+i+at(.49f), v*.10f*r,v*.14f*l);
        e*=de; fast*=brush; kickSweep*=kd;
    }
}
static void sweep(float *s,float beat,int chapter) {
    int start=at(beat),count=at(2.5);
    float phase=0.,n=0.;
    for(int i=0;i<count;i++) {
        float t=(float)i/count;
        phase+=tau*(27.+60.*expf(-13.*t))/rate;
        n+=.042f*(noise()-n);
        float env=expf(-5.4f*t)*fminf(1.,i*.005f)*fminf((count-i)*.001f,1.);
        float v=(sinf(phase)*.24f+n*.47f)*env*(chapter==0?.48f:1.);
        add(s,start+i,v,v+n*env*.082f);
    }
}
float *score(void) {
    float *s=calloc((size_t)frames*2,sizeof(float));
    if(!s) return NULL;
    const int chords[4][5]={{38,50,53,57,64},{34,46,53,57,62},{31,43,50,58,62},{33,45,52,55,61}};
    const int lead[4][8]={{74,77,81,76,77,69,72,76},{74,77,81,84,81,77,74,72},
                          {74,79,82,81,79,74,70,69},{73,76,79,82,81,76,73,69}};
    for(int bar=0;bar<48;bar++) {
        float down=bar*4.f;
        int scene=bar/8,local=bar%8,ch=(bar/2)%4;
        const int *c=chords[ch],*l=lead[ch];
        for(int i=1;i<5;i++) pad(s,down,c[i]+(i==4?0:12),
                     (scene==3?.030f:.044f)*(i==4?.64f:1.),(i-2.5f)*.54f);
        if(scene!=5||local<4) {
            float melody=scene==0?.37f:scene==4?.31f:.23f;
            wire(s,down,l[0]-12,melody*.73f,-.45f);
            wire(s,down+.50f,l[1],melody*.88f,.30f);
            wire(s,down+1.25f,l[2],melody,-.14f);
            if(bar%2==0) wire(s,down+1.75f,l[3],melody*.71f,.64f);
            wire(s,down+2.49f,l[4+(bar%2)],melody*.88f,.53f);
            wire(s,down+3.26f,l[6]-(bar%2?0:12),melody*.77f,-.62f);
            if(bar%2==1) wire(s,down+3.72f,l[7],melody*.65f,.13f);
        } else {
            wire(s,down,c[1]+24,.28f,-.20f);
            if(local<7) wire(s,down+1.5f,l[2],.22f,.43f);
        }
        if(scene==4) {
            for(int j=0;j<8;j++) wire(s,down+j*.5f+.012f,c[1+(j+bar)%4]+12,
                (j%2?.13f:.099f),j%2?.77f:-.74f);
        }
        if(scene>0 && (scene!=5||local<4)) {
            float amp=scene==2?.27f:.32f;
            bass(s,down,c[0]-((scene==3)?12:0),scene==2?1.22f:.73f,amp,3);
            bass(s,down+1.28f,c[0],.49f,amp*.72f,-1);
            bass(s,down+2.51f,c[0]+(bar%2==0?0:12),.55f,amp*.89f,1);
            bass(s,down+3.24f,c[0]+(ch==3?7:0),.40f,amp*.76f,2);
            if(local%4==3) bass(s,down+3.72f,c[0]+12,.27f,amp*.65f,-2);
        } else if(local<6) bass(s,down,c[0],1.45f,.13f,1);
    }
    // Duck the instruments on downbeats before laying the dry drums over them.
    const int beatFrames=20000;
    for(int i=0;i<frames;i++) {
        int beat=i/beatFrames, scene=beat/32;
        float part=(i%beatFrames)*(1.f/beatFrames);
        float dip=scene>0&&scene<5?.31f:.085f;
        float duck=1.-dip*fmaxf(0.,1.-part*3.1f)*fminf(1.,part*150.f);
        s[2*i]*=duck; s[2*i+1]*=duck;
    }
    for(int bar=0;bar<48;bar++) {
        float t=bar*4.f;
        int scene=bar/8,local=bar%8;
        if(local==0) {
            sweep(s,t,scene);
            percussion(s,t,crash,scene==0?.044f:.15f,.33f);
        }
        if(local==7 && scene!=5) percussion(s,t+3.05f,reverse,.29f,-.34f);
        if((scene==0&&local<4)||(scene==5&&local>=4)) {
            percussion(s,t+.01f,rim,.093f,-.47f);
            if(local<7) percussion(s,t+2.76f,closed,.073f,.51f);
            continue;
        }
        float vol=scene==0||scene==5?.66f:1.;
        percussion(s,t,kick,.64f*vol,0.);
        if(scene!=2) percussion(s,t+(bar%2?1.54f:1.75f),kick,.44f*vol,0.);
        percussion(s,t+2.52f,kick,.54f*vol,0.);
        if(scene==3||scene==4) percussion(s,t+3.25f,kick,.36f*vol,0.);
        if(scene!=2) percussion(s,t+1.007f,snare,.40f*vol,.08f);
        percussion(s,t+(scene==2?2.013f:3.006f),snare,.45f*vol,-.04f);
        if(local%4==3) {
            percussion(s,t+3.50f,tom,.23f,-.67f);
            percussion(s,t+3.76f,snare,.18f,.61f);
        } else percussion(s,t+3.53f,rim,.12f,-.41f);
        for(int i=0;i<8;i++) {
            float pitch=(i%2?.071f:.11f)*(scene==2?.72f:1.);
            percussion(s,t+i*.5f+(i%2?.038f:0.),i==5||i==7?openhat:closed,pitch*vol,i%2?-.55f:.63f);
        }
        if(scene==3||scene==4) {
            percussion(s,t+.78f,rim,.16f,-.59f);
            percussion(s,t+2.23f,rim,.13f,.61f);
            percussion(s,t+2.82f,closed,.12f,-.47f);
            percussion(s,t+3.79f,closed,.093f,.49f);
        }
    }
    for(int i=0;i<frames;i++) {
        float envelope=fminf(1.f,fminf(i/(rate*.17f),(frames-i)/(rate*2.15f)));
        s[2*i]*=envelope; s[2*i+1]*=envelope;
    }
    master(s,frames*2,1.74f);
    return s;
}
