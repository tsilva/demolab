#include "score.h"
#include <math.h>
#include <string.h>

enum { tableSize=4096, echoSize=32768, reverbSize=8192 };
static float wave[tableSize+1],note[128];
static inline float osc(float phase) {
    phase-=floorf(phase);
    float idx=phase*tableSize;
    int i=(int)idx;
    return wave[i]+(wave[i+1]-wave[i])*(idx-i);
}
static inline void advance(float *phase,float increment){*phase+=increment;*phase-=floorf(*phase);}
typedef struct {float phase,inc,amp,age,decay,pan;} Bell;
typedef struct {float phase[3][2],inc[3],gain,target;} Chord;
static struct {
    uint64_t frame;
    unsigned step,nextStep,beat,seed,head,bellIndex;
    float kick,kickPitch,kickPhase,snare,hat,snap,hp,prevNoise;
    float bass,subPhase,subInc,subFilter,veil;
    float echo[2][echoSize],room[2][reverbSize],echoFilter[2];
    Bell bells[12];Chord chords[2];
} song;
void score_prepare(void){
    memset(&song,0,sizeof(song));song.seed=93417;
    for(int i=0;i<=tableSize;i++)wave[i]=sinf(6.28318530718f*i/tableSize);
    for(int i=0;i<128;i++)note[i]=440.f*exp2f((i-69)/12.f)/SCORE_RATE;
}
static void bell(int key,float gain,float decay,float pan){
    Bell *v=&song.bells[(song.bellIndex++)%12];
    *v=(Bell){.inc=note[key],.amp=gain,.age=1.f,.decay=decay,.pan=pan};
}
static void tick(unsigned step){
    static const int roots[]={38,34,41,36};
    static const int chords[][3]={{53,57,64},{53,57,62},{52,57,60},{52,55,62}};
    static const int hook[]={74,-1,-1,69,-1,-1,72,-1,-1,-1,65,-1,69,-1,-1,-1,
                             77,-1,-1,-1,-1,76,-1,-1,72,-1,-1,69,-1,-1,-1,-1};
    unsigned beat=step/4,bar=step/16,slot=step%16,change=(bar/2)%4,scene=beat/32;
    int root=roots[change];
    if(step%32==0){
        int bank=(bar/2)%2;song.chords[bank^1].target=0.f;
        Chord *pad=&song.chords[bank];pad->target=1.f;
        for(int i=0;i<3;i++)pad->inc[i]=note[chords[change][i]];
    }
    int drums=(beat>=24 && beat<64)||(beat>=80 && beat<134);
    int sparse=beat<32 || (beat>=80 && beat<88);
    if(drums && (slot%4==0) && (!sparse || slot%8==0)){
        song.kick=1.f;song.kickPitch=1.f;song.kickPhase=.015f;
    }
    if(drums && (slot==4 || slot==12))song.snare=.85f;
    else if(drums && bar%4==3 && (slot==14||slot==15))song.snare=.36f;
    if(drums && (slot%2==0 || (bar%2 && slot==15))){
        song.hat=slot%4==2?.70f:.29f;song.snap=slot%4==2?.9989f:.9963f;
    }
    if(beat<135 && (slot==0 || (drums && (slot==6||slot==10||slot==15)))){
        song.subInc=note[root-12+(slot==15?12:0)];song.bass=slot==0?.95f:.72f;
    }
    if(beat<136){
        if(scene==0 || scene==2){
            if(slot==0 || (slot==10 && bar%2)){
                bell(chords[change][(bar+slot/5)%3]+12,scene==0?.23f:.30f,.999956f,bar%2?.32f:.67f);
            }
        }else{
            int key=hook[step%32];
            if(key>=0)bell(key,.27f,.99991f,slot%3==0?.33f:.69f);
            if(scene>=3 && slot%4==2)bell(chords[change][(step/2)%3]+24,.11f,.99984f,.72f);
        }
    }
    song.beat=beat;
}
void score_render(float *left,float *right,unsigned count){
    for(unsigned i=0;i<count;i++,song.frame++){
        if(song.frame==song.nextStep){
            tick(song.step++);song.nextStep=(unsigned)llround(song.step*(SCORE_RATE*60.0/(116.0*4.0)));
        }
        song.seed=song.seed*1664525u+1013904223u;
        float n=(int32_t)song.seed*(1.f/2147483648.f);
        float high=n-song.prevNoise;song.prevNoise=n;
        song.hp+=.16f*(n-song.hp);
        float k=osc(song.kickPhase)*song.kick;
        advance(&song.kickPhase,(46.f+145.f*song.kickPitch)/SCORE_RATE);
        song.kick*=.99972f;song.kickPitch*=.9987f;
        float sn=(.68f*song.hp+.32f*high)*song.snare;
        song.snare*=.99953f;
        float hh=song.hat*(high*.75f+.25f*n);song.hat*=song.snap;
        advance(&song.subPhase,song.subInc);
        float sub=osc(song.subPhase)+.30f*osc(2.f*song.subPhase)+.19f*osc(3.f*song.subPhase);
        song.subFilter+=.045f*(sub*song.bass-song.subFilter);song.bass*=.99994f;
        float dryL=0,dryR=0;
        for(int j=0;j<12;j++){
            Bell *v=&song.bells[j];if(v->amp<.00014f)continue;
            advance(&v->phase,v->inc);
            float tone=osc(v->phase+.20f*v->age*osc(2.f*v->phase))+.17f*v->age*osc(4.f*v->phase);
            float signal=tone*v->amp*(1.f-v->age*v->age*v->age*v->age);
            dryL+=signal*(1.f-v->pan);dryR+=signal*v->pan;
            v->age*=.99945f;v->amp*=v->decay;
        }
        float padL=0,padR=0;
        for(int b=0;b<2;b++){
            Chord *pad=&song.chords[b];pad->gain+=(pad->target-pad->gain)*.00007f;
            for(int j=0;j<3;j++){
                advance(&pad->phase[j][0],pad->inc[j]*.9983f);
                advance(&pad->phase[j][1],pad->inc[j]*1.0019f);
                float l=osc(pad->phase[j][0])+.22f*osc(pad->phase[j][0]*2.f);
                float r=osc(pad->phase[j][1])+.22f*osc(pad->phase[j][1]*2.f);
                padL+=pad->gain*(l+.31f*r);padR+=pad->gain*(r+.31f*l);
            }
        }
        unsigned h=song.head++;unsigned delay=(h-18621u)&(echoSize-1);
        float eL=song.echo[0][delay],eR=song.echo[1][delay];
        song.echoFilter[0]+=.17f*(eR-song.echoFilter[0]);song.echoFilter[1]+=.17f*(eL-song.echoFilter[1]);
        song.echo[0][h&(echoSize-1)]=dryL+song.echoFilter[0]*.43f;
        song.echo[1][h&(echoSize-1)]=dryR+song.echoFilter[1]*.43f;
        float roomL=song.room[0][(h-3823u)&(reverbSize-1)],roomR=song.room[1][(h-5147u)&(reverbSize-1)];
        song.room[0][h&(reverbSize-1)]=dryL+.18f*sn+.62f*roomR;
        song.room[1][h&(reverbSize-1)]=dryR+.21f*sn+.57f*roomL;
        float duck=1.f-.52f*song.kick;
        float mid=.54f*k+.35f*song.subFilter*duck+.26f*sn;
        float fade=fminf(1.f,(float)song.frame/(SCORE_RATE*.55f))*fminf(1.f,fmaxf(0.f,((float)(DURATION*SCORE_RATE)-song.frame)/(SCORE_RATE*2.7f)));
        left[i]=fade*(mid+.081f*hh+duck*(dryL+.52f*eL+.17f*roomL+.07f*padL));
        right[i]=fade*(mid+.049f*hh+duck*(dryR+.52f*eR+.17f*roomR+.07f*padR));
    }
    master_bus(left,right,count);
}
