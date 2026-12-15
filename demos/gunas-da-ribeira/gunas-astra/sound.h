#define BEAT 20000
#define N (BEAT*192)
#define Hz 48000
static float mixbuf[N+1][2],echoes[N+1][2];
static unsigned rng=56789;
static float noise(){
 rng^=rng<<13;rng^=rng>>17;rng^=rng<<5;
 return (int)rng*4.65661287e-10f;
}
static float sn(float x){return sinf(x*6.283185307f);}
static float env(float a){return expf(-a);}
static float sat1(float x){return fminf(1,fmaxf(0,x));}
static void add(int i,float x,float pan,float wet){
 for(int s=0;s<2;s++){
  float a=x*(1+(s?pan:-pan));
  mixbuf[i][s]+=a;echoes[i][s]+=a*wet;
 }
}
// Sympathetic double course strings, detuned fifth and octave resonances
__attribute__((noinline))
static void note(int start,int key,int length,float vol,int mode,float pan){
 float f=36.708096f/Hz*exp2f(key/12.f);
 float ph=0,lp=0,osc=0;
 for(int k=0;k<length&&k+start<N;k++){
  int i=k+start;
  float t=k*(1.f/Hz),p=f*k,a=0;
  float tail=sat1((length-k)*.0008f),b=(i%BEAT)*(1.f/BEAT);
  float duck=.23f+.77f*sat1(b*4);
  switch(mode){
  case 0:{
   float hard=env(t*10);
   float attack=sn(p*2.013f)*(.23f+.52f*hard)+.36f*sn(p*3.003f)+.29f*hard*sn(p*5.02f);
   float l=p+.009f*sn(5*t);
   a=(sn(l+attack*.14f)+sn(l*1.004f)*.7f+attack+.22f*hard*sn(p*6.015f)+.055f*noise()*env(t*58))*env(t*3.95f)*sat1(t*750);
   break;
  }
  case 1:{
   ph+=f*(1+.004f*sn(t*5));
   float saw=(ph-floorf(ph))+(p*1.005f-floorf(p*1.005f))-1;
   lp+=(saw-lp)*(.065f+.12f*env(9*t));
   a=(lp+.5f*sn(p*.996f))*sat1(t*3.5f)*sat1((length-k)*.00009f)*duck;
   break;
  }
  case 2:{
   float q=p-.16f*env(54*t);
   float r=sn(q)+.29f*sn(q*2)+.133f*sn(q*3.005f+sn(t*2.4f));
   a=tanhf(1.43f*r+sn(4*q)*.17f*env(t*5))*sat1(t*170)*duck;
   break;
  }
  case 3:{
   ph+=f*(1+.008f*sn(5.43f*t)*sat1(t*6));
   float q=ph+sn(ph*2)*.063f*env(4*t);
   float signal=sn(q)+.57f*sn(ph*1.007f)+.4f*sn(ph*.995f)+.27f*sn(ph*2)+.24f*sn(ph*3.002f);
   a=tanhf(signal)*sat1(t*70)*(.62f+.38f*duck);
   break;
  }
  case 4:
   a=tanhf(1.6f*sn(t*49-2.65f*env(36*t)-.24f*env(261*t)))*env(8.9f*t)+noise()*.3f*env(340*t);
   break;
  case 5:{
   float x=noise();
   lp+=(x-lp)*.32f;
   a=(sn(181*t-.8f*env(t*62))*1.07f*env(23*t)+(.42f*x+1.24f*lp)*env(14*t)*(1+.44f*sn(85*t)*env(40*t)));
   break;
  }
  case 6:{
   float x=noise();a=(x-lp)*env(t*key);lp=x;
   break;
  }
  case 7:{
   float rise=(float)k/length;
   float x=noise();lp+=(x-lp)*(.014f+.43f*rise*rise);
   osc+=(lp-osc)*.02f;
   a=(lp-osc+.29f*sn((t*68+t*t*33)))*rise*rise;
   break;
  }
  }
  add(i,a*tail*vol,pan,mode==0?.45f:mode==3?.37f:mode==1?.28f:mode==5?.13f:0);
 }
}
static const signed char harmony[4][5]={{0,12,15,19,26},{-2,10,14,17,24},{-4,8,12,15,19},{-5,7,11,14,17}};
static const signed char lick[4][8]={{24,31,36,39,38,31,27,26},{22,29,34,38,36,34,29,26},{20,27,31,36,34,32,31,27},{19,26,29,35,36,35,32,29}};
static const signed char lead[8][8]={{39,0,0,38,36,0,31,0},{34,0,0,36,38,0,41,0},{39,0,0,36,31,0,27,29},{35,0,0,32,29,0,26,0},{36,0,38,39,43,0,0,41},{38,0,34,0,29,0,34,38},{36,0,31,0,27,0,24,27},{26,0,29,32,35,0,0,0}};
static AudioQueueRef aq;
static AudioQueueBufferRef ab;
static void played(void*ref,AudioQueueRef a,AudioQueueBufferRef b){}
static void music(){
 for(int bar=0;bar<48;bar++){
  int i=bar*4*BEAT,c=bar%4,r=harmony[c][0];
  int drop=(bar>=16&&bar<24)||(bar>=32&&bar<44);
  int run=bar>=32&&bar<40;
  int drums=(bar>=4&&bar<24)||(bar>=28&&bar<44);
  int fill=(bar%8==7);
  for(int j=1;j<=4;j++)
   note(i,harmony[c][j]+12,BEAT*4,.051f,1,(j%2?.54f:-.54f));
  if(bar<16||bar>=40||(!drop&&bar<28)){
    for(int j=0;j<8;j++){
     int l=lick[c][j]+12;
     int k=i+j*10000+(j%2)*280;
     if(bar==47&&j>3)break;
     note(k,l,43000,(j%2?.092f:.113f),0,-.23f);
     if(j%2==0)note(k+427,l-12,45000,.079f,0,.42f);
     if((bar%4==3||bar>=8)&&j==6)note(k+4900,l+3,23000,.064f,0,.25f);
    }
  }
  if(drop||bar>=8&&bar<12||bar>=24&&bar<28){
    for(int j=0;j<8;j++){
      int key=lead[bar%8][j];if(!key)continue;
      int k=j+1;while(k<8&&!lead[bar%8][k])k++;
      note(i+j*10000,key+12,(k-j)*10000-510,drop?.152f:.081f,drop?3:0,.14f);
      note(i+j*10000+118,key,(k-j)*10000,.088f,0,-.32f);
    }
  }
  if(bar>=2&&bar<46){
    note(i,r<0?r+12:r,drop?28000:79000,drop?.275f:.185f,2,0);
    if(drop){
     note(i+30000,r+12,9000,.259f,2,0);
     note(i+41700,r<0?r+12:r,15500,.259f,2,0);
     note(i+59500,r+12,12500,.26f,2,0);
     note(i+74900,r+19,4800,.24f,2,0);
    }
  }
  if((bar%8==7)||(bar==3))note(i-4*BEAT,0,8*BEAT,.23f,7,0);
  if(bar%8==0&&bar>0)note(i,3,64000,.083f,6,.22f);
  if(!drums)continue;
  for(int j=0;j<16;j++){
    int k=i+j*5000+(j%2)*294;
    if(fill&&j>13)continue;
    int mask=run?0x0401:drop?(bar%2?0x4829:0x2441):0x4041;
    if(mask>>j&1)note(k,0,15300,.74f,4,0);
    if((run?(j==4||j==12):(j==8))||(fill&&j>=10&&!(j%2))){
      note(k,0,16000,.41f,5,0);
      note(k+515,0,14900,.17f,5,.34f);
    }
    if(j==7||j==15)note(k,0,5400,.085f,5,-.4f);
    if(drop||j%2==0||fill)note(k,j%4==2?22:93,11200,(j%2?.034f:.071f),6,noise()*.43f);
    if(fill&&j>10)note(k+2470,100,3100,.053f,6,.66f);
  }
 }
 for(int i=0;i<N;i++)for(int s=0;s<2;s++){
  float a=i>=15000?echoes[i-15000][!s]:0;
  float b=i>=11031?echoes[i-11031][s]:0;
  float v=(a*.48f+b*.24f);
  echoes[i][s]+=v;
  mixbuf[i][s]=.78f*tanhf(1.41f*(mixbuf[i][s]+v))*sat1(i/2200.f)*sat1((N-i)/122000.f);
 }
#ifndef TEST
 AudioStreamBasicDescription fmt={Hz,kAudioFormatLinearPCM,kAudioFormatFlagIsFloat|kAudioFormatFlagIsPacked,8,1,8,2,32,0};
 AudioQueueNewOutput(&fmt,played,NULL,NULL,NULL,0,&aq);
 if(aq){
 if(AudioQueueAllocateBuffer(aq,N*8,&ab)){aq=NULL;return;}
 memcpy(ab->mAudioData,mixbuf,N*8);ab->mAudioDataByteSize=N*8;
 AudioQueueEnqueueBuffer(aq,ab,0,NULL);
 AudioQueuePrime(aq,0,NULL);
 }
#endif
}
static void play(){if(aq)AudioQueueStart(aq,NULL);}
