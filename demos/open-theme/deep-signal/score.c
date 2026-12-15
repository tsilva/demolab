#include "score.h"
#include <math.h>

void stereo(float *tap, float *out, float l, float r);
static const float frequencies[] = {
    73.4162f,77.7817f,82.4069f,87.3071f,92.4986f,97.9989f,
    103.8262f,110.0000f,116.5409f,123.4708f,130.8128f,138.5913f
};
static const int harmony[8][4] = {
    {0,3,7,14}, {-4,3,5,12}, {-2,5,9,12}, {-5,2,7,10},
    {-4,3,7,12}, {-2,5,9,14}, {0,3,7,15}, {-5,2,9,13}
};
static const int arpeggio[] = {0,2,1,3, 0,2,3,1, 0,2,1,3, 2,1,3,2};
static const int lead[4][8] = {
    {7, 7, 12, 14, 15, 14, 12, 7},
    {10, 10, 12, 15, 17, 15, 12, 10},
    {9, 9, 12, 14, 17, 14, 12, 9},
    {7, 7, 10, 14, 13, 10, 9, 5}
};
static inline float cycle(float p) { return p-floorf(p); }
static inline float clamp(float x) { return fminf(1.f,fmaxf(0.f,x)); }
static inline float curve(float x) { x=clamp(x); return x*x*(3.f-2.f*x); }
static inline float osc(float phase) {
    float x=2.f*cycle(phase+.5f)-1.f;
    float y=4.f*x*(1.f-fabsf(x));
    return y+.224f*y*(fabsf(y)-1.f);
}
static inline float freq(int n) { return frequencies[n+12-(n+12)/12*12]*(n<0?.5f:n<12?1.f:n<24?2.f:4.f); }
static inline float saw(float phase) {
    float x=cycle(phase);
    return 2.f*x-1.f-.16f*osc(x);
}
static inline float env(float t,float rate) { return 1.f/(1.f+t*rate); }
static inline float noteEnv(float t,float length,float release) {
    return clamp(t*220.f)*curve((length-t)/release);
}
static inline void voice(float *l,float *r,float signal,float pan) {
    *l+=signal*(1.f-pan);
    *r+=signal*(1.f+pan);
}

void renderScore(Score *score, float *out, unsigned count, int muted) {
    for(unsigned i=0;i<count;i++,out+=2,score->frame++) {
        const double clock=score->frame*(128.0/(60.0*RATE));
        const float t=(float)(score->frame/(double)RATE);
        const int beat=(int)clock, bar=beat/4;
        const int step=(int)(clock*4.)&15;
        const float q=(float)(clock-beat), sub=(float)(clock*4.-floor(clock*4.));
        const float dt=q*.46875f, ds=sub*.1171875f;
        const int act=bar<8?0:bar<18?1:bar<28?2:bar<40?3:bar<50?4:bar<60?5:6;
        const int change=(bar/2)&3;
        const int *chord=harmony[change+(bar>=50?4:0)];
        const float beatFade=act==6?0.f:act==4?.37f:act==0?curve((t-8.f)/5.f):1.f;
        const float speed=act==2?.91f:act==5?1.f:.77f;
        score->noise=score->noise*1664525u+1013904223u;
        const float rnd=(int32_t)score->noise*(1.f/2147483648.f);
        score->low+=(rnd-score->low)*.115f;
        score->hiss+=(rnd-score->hiss)*.57f;
        const float snap=rnd-score->low, air=rnd-score->hiss;
        float l=0.f,r=0.f;

        // Kick with a falling pitch and a quiet transient.
        if(act>=1 && act<6 && (act!=4 || (beat&1)==0)) {
            const float kick=osc(dt*48.f+1.6f*(1.f-expf(-dt*44.f)));
            const float envelope=env(dt,28.f)*env(dt,18.f)*(1.f-curve((dt-.28f)*8.f));
            voice(&l,&r,beatFade*(kick*.51f*envelope*clamp(dt*475.f)+snap*.05f*env(dt,1300.f)),0.f);
        }

        // Snare, gated metallic hats, and a short tom fill every eighth bar.
        if(beat&1 && act>0 && act<6) {
            const float sd=dt;
            const float body=osc(sd*164.f+.48f*(1.f-expf(-sd*49.f)));
            const float clap=(snap*.75f+air*1.35f)*env(sd,58.f)*env(sd,25.f);
            const float flam=env(fabsf(sd-.013f),370.f)*air*.21f;
            const float sn=(clap+flam+body*.26f*env(sd,32.f))*noteEnv(sd,.255f,.047f);
            voice(&l,&r,beatFade*.218f*sn,-.06f);
        }
        if(act<6 && (step&1 || (step&3)==2 || (act==5 && (step&7)==0))) {
            const int open=(step&3)==2;
            const float metallic=osc(t*3179.9f)*osc(t*4981.7f)+osc(t*6767.2f)*osc(t*2399.7f);
            const float hat=(air*1.6f+metallic*.25f)*env(ds,open?35.f:80.f)*env(ds,open?43.f:130.f);
            voice(&l,&r,beatFade*speed*(open?.15f:.093f)*hat*clamp(ds*575.f),open?.33f:-.28f);
        }
        if((bar&7)==7 && act>0 && act<6 && step>10) {
            const float tom=osc(ds*(106.f+9.f*(step%3))+1.1f*(1.f-expf(-ds*47.f)));
            voice(&l,&r,tom*env(ds,26.f)*.095f*noteEnv(ds,.112f,.034f),.19f*(step-13));
        }

        // Sidechained pulse bass follows a separate sequence in each movement.
        const int bassOn=act==2?((0xEEDA>>step)&1):act==3?((0xD4EE>>step)&1):((0xEEEE>>step)&1);
        const int bassNote=chord[0]+((step==11||step==15)?12:0);
        const float hz=freq(bassNote)*.5f;
        const float pump=.48f+.52f*curve(dt*7.6f);
        const float raw=.47f*saw(ds*hz)+.27f*saw(ds*hz*2.013f)+.53f*osc(ds*hz);
        score->bass+=((bassOn?raw:0.f)-score->bass)*(.058f+.15f*env(ds,43.f));
        const float bassEnv=noteEnv(ds,.116f,.030f)*env(ds,12.f);
        voice(&l,&r,score->bass*.41f*pump*bassEnv*beatFade*(act==4?.62f:1.f),0.f);

        // A four-note pad stays continuous across beats and breathes at chord changes.
        const float padGate=.16f+.84f*curve(fminf((float)(clock-floor(clock*.125)*8.)*.68f,(float)(8.-clock+floor(clock*.125)*8.)*3.f));
        for(int v=0;v<4;v++){
            const float f=freq(chord[v])*(v==0?1.f:2.f);
            const float bend=.32f*osc(t*.17f+v*.63f)+.09f*osc(t*.39f-v*.77f);
            const float a=osc(t*f+bend), b=osc(t*(f*1.0019f)-bend), c=osc(t*f*2.f+bend*.6f);
            const float amp=(.036f+.016f*osc(t*.19f+v*.37f))*padGate*(.69f+.31f*pump);
            voice(&l,&r,(a*.54f+b*.35f+c*.11f)*amp,(v-1.5f)*.39f);
        }

        // FM arpeggio and answering glass lead. The same motif returns at the climax.
        if(act!=6 && (act!=4 || !(step&1)) && (act!=0 || !(step&1))) {
            const int octave=step==3||step==11?12:0;
            const float f=freq(chord[arpeggio[step]]+octave)*2.f;
            const float d=ds;
            const float bell=osc(d*f+.74f*osc(d*f*2.01f)*env(d,32.f));
            const float overtone=osc(d*f*2.997f)*.11f*env(d,61.f);
            const float rise=act==0?curve(t*.19f):1.f;
            const float amp=(act==4?.13f:act==5?.13f:.099f)*rise*pump;
            voice(&l,&r,(bell+overtone)*noteEnv(d,.1165f,.024f)*env(d,26.f)*amp,((step*7%11)-5)*.11f);
        }
        if(act==3 || act==5 || (act==4 && bar>=47)) {
            const int eighth=(int)(clock*2.);
            const int phrase=eighth&15;
            const int index=phrase/2;
            const float f=freq(lead[(bar/2)&3][index]+12)*2.f;
            const float d=(float)(clock-floor(clock))*.46875f;
            const float eo=noteEnv(d,index==2?.286f:.438f,.11f);
            const float vib=.029f*osc(d*5.45f);
            const float melody=osc(f*d+vib+.64f*osc(f*d*1.0006f)*env(d,26.f))
                          +.28f*osc(f*d*2.f-vib)+.13f*osc(f*d*3.f);
            voice(&l,&r,melody*eo*.104f*(.67f+.33f*pump)*(act==4?.55f:1.f),.13f*osc(t*.24f));
        }

        // Filtered noise gives the cuts a common rising breath.
        const float into=(float)(clock-floor(clock*.125)*8.);
        const float lift=curve((into-6.2f)/1.8f)*env(8.f-into,1.3f);
        float impact=0.f;
        if((bar==8||bar==18||bar==28||bar==40||bar==50) && (beat&3)<2)
            impact=env((beat&3)*.469f+dt,12.f)*.16f;
        voice(&l,&r,(snap*.42f+score->low*.71f)*(lift*.074f+impact),.52f*osc(t*.48f));

        const float burst=t-106.875f;
        if(burst> -1.875f && burst<3.75f) {
            const float entry=curve((burst+1.875f)/1.875f);
            const float charge=entry*(1.f-curve(burst*2.6f));
            const float chargePhase=(burst+1.875f)*(36.f+36.f*(burst+1.875f));
            voice(&l,&r,(osc(chargePhase)*.07f+air*.068f)*charge,.22f*osc(t*2.8f));
            if(burst>=0.f) {
                const float blow=osc(burst*39.f+1.9f*(1.f-expf(-burst*29.f)))*env(burst,13.f);
                const float trail=(air*.105f+score->low*.27f)*env(burst,6.f);
                voice(&l,&r,(blow*.21f+trail)*curve(burst*280.f)*curve(3.75f-burst),0.f);
            }
        }
        const float master=curve(t*.97f)*curve((120.f-t)*.24f);
        stereo(score->delay[score->tap],out,l*master,r*master);
        if(++score->tap==DELAY) score->tap=0;
        if(muted || t>=120.f) out[0]=out[1]=0.f;
    }
}
