#include <math.h>
#define RATE 44100.
#define SAMPLES 5292000
#define BEAT 20671.875f
static float *mix,*sendfx;
static float sat(float a){return fminf(1,fmaxf(0,a));}
static float wave(float p){return sinf(6.2831853f*p);}
static float saw(float p){return (p-floorf(p)) * 2-1;}
static float rnd(void){static unsigned r=417;r=r*1664525u+1013904223u;return (int)r*4.65661287e-10f;}
static float freq(float n){return 440*exp2f((n-69)/12);}
static void note(int type,float beat,int key,float len,float vol,float pan){
    int start=roundf(beat*BEAT),end=fminf(len*BEAT,SAMPLES-start);
    float hz=freq(key)/RATE,l=vol*sqrtf(.5f-pan*.5f),r=vol*sqrtf(.5f+pan*.5f);
    float prev=0,low=0,band=0;
    for(int i=0;i<end;i++){
        float p=i*hz,t=i*(1.f/44100),x=i/(float)end,n=rnd(),h=n-prev,a=0,wet=.25f;
        prev=n;
        switch(type){
        case 0: // kick
            a=(wave(49*t+2.6f*(1-expf(-65*t))+.24f*(1-expf(-520*t)))*1.32f+.3f*h*expf(-450*t))*expf(-6*t);
            a=fmaxf(-1,fminf(1,a));wet=0;break;
        case 1: // snare
            a=(wave(176*t+.55f*(1-expf(-190*t)))*expf(-29*t)+n*(.52f+.45f*wave(73*t)*sat(1-26*t))*expf(-13*t));break;
        case 2:
            a=(h*.68f+.2f*wave(7021*t)*wave(3371*t))*expf(-5.4f*x);wet=.12f;break;
        case 3: // resonant bass
            low+=(saw(p)+saw(p*2.005f)*.38f-low)*(.028f+.22f*expf(-18*t));
            a=(.82f*wave(p)+.67f*low)*sat(t*240)*sat((1-x)*7);wet=0;break;
        case 4: // slow strings
            low+=(saw(p*1.003f)+saw(p*.997f)+saw(p*.501f)-low)*.063f;
            a=(low+.65f*wave(p))*sat(t*2.2f)*sat(2.6f-2.6f*x)*(.73f+.23f*wave(.73f*t+pan));wet=.62f;break;
        case 5: // glass
            a=(wave(p+(.42f*expf(-9*t)+.06f)*wave(2.001f*p))+.34f*wave(1.002f*p)+.14f*wave(3.998f*p))*sat(510*t)*expf(-5*x);wet=.7f;break;
        case 6: // saw lead
            low+=(saw(p*.993f)+saw(p*1.008f)+saw(p)+saw(p*2.003f)*.44f-low)*(.08f+.38f*expf(-6*t));
            a=(low*.63f+wave(p)*.42f)*sat(t*110)*sat(5-5*x)*(.55f+.45f*expf(-4*x));wet=.52f;break;
        case 7: // air
            low+=(.012f+.4f*x*x)*(n-low);
            band+=.007f*(low-band);
            a=(low-band)*x*x+wave(t*52*(1+.58f*x*x)+.12f*wave(8*t))*x*x*.12f;break;
        default:
            low+=.12f*(n-low);
            a=(low*1.5f+.28f*wave(36*t+3*(1-expf(-8*t))))*expf(-4.3f*x);wet=.55f;
        }
        a*=sat((end-i)*.003f);
        float *d=(type==0||type==1||type==2)?mix:sendfx;
        d[(i+start)*2]+=l*a;d[(i+start)*2+1]+=r*a;
        if(wet>0){
            int k=2*(i+start+15504);
            if(k<2*SAMPLES){sendfx[k]+=r*a*wet*.56f;sendfx[k+1]+=l*a*wet*.56f;}
            k+=31008;
            if(k<2*SAMPLES){sendfx[k]+=l*a*wet*.32f;sendfx[k+1]+=r*a*wet*.32f;}
        }
    }
}
static const int harmony[][5]={{38,53,57,60,64},{34,53,57,62,65},{41,53,57,60,67},{36,52,55,60,62},{31,50,53,58,62},{33,52,55,57,61}};
static const int form[]={0,1,2,3,1,4,0,3,0,1,2,3,1,4,0,5,1,2,0,3,4,1,0,5,0,1,2,3,1,3,0,0};
static int drums(int b){return (b>=48&&b<62)||(b>=64&&b<126)||(b>=160&&b<223);}
static void compose(void){
    mix=calloc((SAMPLES+2048)*2,4);sendfx=calloc(2*SAMPLES,4);
    for(int part=0;part<8;part++){
        int b=part*32;
        note(8,b,0,6,.45,0);
        if(part<7)note(7,b+24,0,8,.35,0);
        for(int j=0;j<4;j++){
            int s=b+8*j;
            const int *c=harmony[form[part*4+j]];
            for(int i=0;i<4;i++)note(4,s,c[1+i],10,.081,(i&1)?.58:-.58);
            if(!drums(s))note(4,s,c[0],9,.146,0);
            for(int i=0;i<8;i++){
                int k=s+i;
                if(drums(k)){
                    note(0,k,0,1,.85,0);
                    if(k&1)note(1,k,0,.7,.52,-.08);
                    note(2,k+.5,0,.42,.24,.33);
                    if(part>=3){note(2,k+.25,0,.19,.096,-.46);note(2,k+.75,0,.17,.115,-.46);}
                    for(int z=1;z<=3;z++)note(3,k+.25*z,c[0]+((z==3&&i%2)?12:0),.247,z==2?.43:.34,0);
                }else if((part==1||part==4)&&i%2==0)note(0,k,0,1,.44,0);
                if(k>=16&&k<248){
                    static const int arp[]={1,3,2,4,2,3,1,2,1,3,4,2,3,2,4,3};
                    int count=(part==2||part==3||part==6)?4:2;
                    for(int a=0;a<count;a++){
                        int idx=(i*count+a)%16;
                        if((part==7||part==0||part==4)&&idx%3)continue;
                        note(5,k+a/(float)count,c[arp[idx]]+12+(idx==6?12:0),1.25,a?.078:.128,(idx%3-1)*.52f);
                    }
                }
            }
            if(part==3||part==5||part==6||part==4||part==7){
                static const int phrase[][6]={{81,79,77,76,74,72},{77,76,74,72,69,72},{81,84,86,84,81,79},{79,76,72,74,76,79}};
                static const float pos[]={0,1.5,2,3.5,5,6.5,8};
                for(int m=0;m<6;m++){
                    int key=phrase[j][m];
                    if(j==3&&(part==3||part==5)&&key==72)key=73;
                    if(j==3&&part==7)key=m?74:77;
                    if(part==7&&j==3&&m>1)continue;
                    if(part==4||part==7)note(5,s+pos[m],key-12,4,.21,.08);
                    else{
                        note(6,s+pos[m],key-12,pos[m+1]-pos[m],.174,-.14);
                        note(6,s+pos[m],key,pos[m+1]-pos[m],.085,.27);
                    }
                }
            }
        }
        if(part==1||part==2||part==4||part==5){
            for(int i=0;i<24;i++)note(1,b+28+(i<8?i*.25f:2+(i-8)*.125f),0,.35,.08+i*.011,(i&1)?.36:-.36);
        }
    }
    // four line feedback network
    float *tail=calloc(4*4096,4),lp[4]={0};
    for(int i=0;i<SAMPLES;i++){
        float beat=i/BEAT,duck=drums((int)beat)?.25f+.75f*sat((beat-floorf(beat))*3.8f):1;
        float sum=0;
        int idx[4]={i%2111,4096+i%2477,8192+i%3019,12288+i%3559};
        for(int j=0;j<4;j++){lp[j]+=.37f*(tail[idx[j]]-lp[j]);sum+=lp[j];}
        for(int j=0;j<4;j++)tail[idx[j]]=sendfx[2*i+(j&1)]*.22f+.84f*(lp[j]-.5f*sum);
        for(int j=0;j<2;j++){
            int k=i*2+j;
            float v=mix[k]+duck*(sendfx[k]+lp[j]+lp[3-j]*.46f);
            mix[k]=.75f*v/sqrtf(.81f+v*v)*sat((256-beat)*.18f)*sat(beat*2);
        }
    }
    free(tail);free(sendfx);
}
