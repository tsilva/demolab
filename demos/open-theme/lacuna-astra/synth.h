#include <math.h>
#include <stdint.h>
#include <stdatomic.h>
#define RATE 48000
#define LENGTH 120.0
static float hz[128], delayL[32768], delayR[32768];
static uint64_t sampleIndex;
static _Atomic(int) muted;
static float sine(float phase){ return sinf(6.28318530718f*phase); }
static float frac(float x){return x-floorf(x);}
static float clampf(float x,float a,float b){return fminf(b,fmaxf(a,x));}
static float smooth(float a,float b,float x){float q=clampf((x-a)/(b-a),0,1);return q*q*(3-2*q);}
static float blep(float p,float dt){if(p<dt){p/=dt;return p+p-p*p-1;}if(p>1-dt){p=(p-1)/dt;return p*p+p+p+1;}return 0;}
static float saw(float phase,float freq){float p=frac(phase);return 2*p-1-blep(p,freq/RATE);}
static void synthInit(double start){for(int i=0;i<128;i++)hz[i]=440*powf(2,(i-69)/12.f);sampleIndex=(uint64_t)(start*RATE);memset(delayL,0,sizeof delayL);memset(delayR,0,sizeof delayR);}
static void synth(float *out,int frames){
 static const int roots[]={38,34,41,36};
 static const int arp[]={0,7,12,15,19,15,12,7,0,7,10,15,19,22,19,7};
 static const int melody[]={19,0,15,0,14,0,10,12,7,0,10,0,12,0,15,14};
 for(int i=0;i<frames;i++,sampleIndex++){
  float t=(float)((double)sampleIndex/RATE),beat=t*(128.f/60),bt=frac(beat),six=frac(beat*4),half=frac(beat*2);
  int bar=(int)(beat*.25),chapter=bar/16,root=roots[(bar/4)&3];
  uint32_t rnd=(uint32_t)sampleIndex*747796405u+2891336453u;rnd=((rnd>>((rnd>>28)+4))^rnd)*277803737u;rnd=(rnd>>22)^rnd;
  float ns=(float)(rnd&65535)/32768-1;
  float pump=1-.48*expf(-bt*7),attack=smooth(0,7.5,t),drums=smooth(6,7.5,t);
  if(bar>=60)drums*=1-smooth(112.5,118,t);
  float kick=sine(22.5*bt+5.0*(1-expf(-bt*35)))*expf(-bt*13)*(1-expf(-bt*400))*.64;
  kick+=ns*expf(-bt*180)*.055;
  float sn=frac(beat*.5+.5)*2;
  float snare=(ns*.20+sine(t*182)*.085)*expf(-sn*18)*(1-expf(-sn*300));
  float hat=(ns-sine(t*10331)*.2)*expf(-half*(chapter==2?38:62))*.045;
  float groove=(kick+snare+hat)*drums;
  float bassF=hz[root],bassEnv=(1-expf(-bt*60))*expf(-bt*3);
  float bass=(sine(bassF*t)*.19+saw(bassF*t,bassF)*.035+sine(bassF*2*t)*.035)*bassEnv*pump*attack;
  float padL=0,padR=0;
  for(int j=0;j<3;j++){
   int note=root+24+(j==1?3:(j==2?7:0));if(((bar/4)&3)!=0&&j==1)note++;
   float f=hz[note],level=.034*(.6+.4*sine(t*.09+j));
   padL+=level*(sine(t*f)+.33*sine(t*f*2.002));padR+=level*(sine(t*f*1.0014+.13)+.33*sine(t*f*1.998));
  }
  float chordBlend=smooth(0,.3,frac(beat/16))* (1-smooth(.94,1,frac(beat/16)));
  float padGain=chordBlend*pump*smooth(0,4,t);
  int step=(int)(beat*4),interval=arp[step&15];if(((bar/4)&3)!=0&&interval==15)interval++;int note=root+24+interval;float f=hz[note];
  float pluckEnv=(1-expf(-six*90))*expf(-six*(chapter==2?4:6));
  float pluck=(sine(t*f)+.35*sine(t*f*2)+.12*sine(t*f*3))*pluckEnv*.075*attack;
  if(chapter==0)pluck*=.3;if(chapter==3)pluck*=.6;
  float pan=.5+.4*sine(step*1.73);
  int mn=melody[((int)(beat*2))&15];float lead=0;
  if(mn&&chapter>=1){float mf=hz[root+24+mn];lead=(sine(mf*t+.002*sine(t*5))+.2*sine(mf*2*t))*expf(-half*4)*(1-expf(-half*70))*.055;}
  float air=ns*.035*powf(smooth(24,30,fmodf(t,30)),2)*(1-smooth(117,120,t));
  int ptr=(int)sampleIndex&32767,echo=(ptr-16875)&32767;
  float echoL=delayL[echo],echoR=delayR[echo];
  delayL[ptr]=pluck*pan+lead*.65+echoR*.43;delayR[ptr]=pluck*(1-pan)+lead*.35+echoL*.43;
  float l=groove+bass+padL*padGain+pluck*pan+lead*.6+echoL*.44+air;
  float r=groove+bass+padR*padGain+pluck*(1-pan)+lead*.4+echoR*.44+air;
  float volume=smooth(0,2,t)*(1-smooth(115,120,t))*.84;
  out[i*2]=(muted||t>=LENGTH)?0:tanhf(l*1.25)*volume;
  out[i*2+1]=(muted||t>=LENGTH)?0:tanhf(r*1.25)*volume;
 }
}
