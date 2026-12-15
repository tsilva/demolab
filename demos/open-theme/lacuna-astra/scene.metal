#include <metal_stdlib>
using namespace metal;
struct U { float2 size; float time; float pad; };
struct V { float4 position [[position]]; };
vertex V vertexMain(uint n [[vertex_id]]) { float2 p=float2((n<<1)&2,n&2); return {float4(p*2-1,0,1)}; }
float hash(float n){return fract(sin(n*127.1)*43758.5453);}
float hash3(float3 p){return fract(sin(dot(p,float3(127.1,311.7,74.7)))*43758.5453);}
float noise(float3 p){float3 i=floor(p),f=fract(p); f=f*f*(3-2*f); return mix(mix(mix(hash3(i),hash3(i+float3(1,0,0)),f.x),mix(hash3(i+float3(0,1,0)),hash3(i+float3(1,1,0)),f.x),f.y),mix(mix(hash3(i+float3(0,0,1)),hash3(i+float3(1,0,1)),f.x),mix(hash3(i+float3(0,1,1)),hash3(i+1),f.x),f.y),f.z);}
float fbm(float3 p){float v=0,a=.5;for(int i=0;i<4;i++){v+=a*noise(p);p=p*2.03+13.2;a*=.5;}return v;}
float2 rot(float2 p,float a){float c=cos(a),s=sin(a);return float2(c*p.x-s*p.y,s*p.x+c*p.y);}
float3 palette(float x){return .5+.5*cos(6.28318*(float3(.02,.18,.35)+x));}
float3 sky(float3 d,float t){
 float n=fbm(d*3+float3(0,0,t*.006));
 float3 c=mix(float3(.00008,.00012,.0004),float3(.001,.002,.005),n*n);
 float band=pow(max(0.,1.-abs(d.y+.18*sin(d.x*3))*.9),8.);
 c+=float3(.007,.003,.012)*pow(n,3.)*band;
 float3 grid=d*420.;float3 id=floor(grid);float s=hash3(id);
 float star=pow(max(0.,1.-length(fract(grid)-.5)*2.),12.)*step(.994,s);
 c+=star*(.6+1.6*hash3(id+2))*mix(float3(.5,.7,1),float3(1,.75,.45),hash3(id+7));return c;
}
float3 camera(float2 p,float3 ro,float3 ta,float roll){float3 w=normalize(ta-ro),u=normalize(cross(w,float3(0,1,0))),v=cross(u,w);p=rot(p,roll);return normalize(p.x*u+p.y*v+1.65*w);}
float pulse(float t){return exp(-fract(t*128./60.)*6.);}
float3 hole(float2 uv,float t){
 float3 ro=float3(0,.8+.35*sin(t*.09),9.2-.018*t);
 float3 rd=camera(uv,ro,float3(0),.08*sin(t*.1)),p=ro,d=rd,col=0.;float trans=1.;
 for(int i=0;i<100;i++){
  float r=length(p);if(r<1.3){trans=0.;break;}if(r>20.)break;
  float stepSize=clamp(r*.085,.055,.65);
  float3 nextD=normalize(d-normalize(p)*stepSize*1.65/(r*r));
  float3 nextP=p+nextD*stepSize;
  float integral=abs(smoothstep(-.075,.075,nextP.y)-smoothstep(-.075,.075,p.y));
  float alpha=integral/max(.15,abs(nextD.y));
  if(alpha>.001){
   float k=clamp(-p.y/(nextP.y-p.y+.00001),0.,1.);float3 q=mix(p,nextP,k);
   float radial=length(q.xz),ang=atan2(q.z,q.x);
   float disk=smoothstep(1.65,2.1,radial)*(1.-smoothstep(4.4,5.5,radial));
   float grain=.65+.35*sin(radial*24.-ang*3.-t*2.+noise(q*5.)*3.);
   float3 fire=mix(float3(1.,.12,.02),float3(1.8,1.2,.60),exp(-max(0.,radial-2.)*.7));
   float density=alpha*disk*grain;
   col+=trans*fire*density*.7*(1.+q.x*.12);trans*=exp(-density*.65);
  }
  p=nextP;d=nextD;
 }
 col+=trans*sky(d,t);
 float radius=length(uv);float ring=abs(radius-.43);
 col+=float3(.12,.032,.006)*exp(-ring*18.);
 return col;
}
float2 relicMap(float3 p,float t){
 float floorD=p.y+3.1;
 p.xz=rot(p.xz,t*.15);p.yz=rot(p.yz,.25*sin(t*.21));
 float3 q=p;float scale=1.;
 for(int i=0;i<5;i++){
  q=abs(q);if(q.x<q.y){float k=q.x;q.x=q.y;q.y=k;}if(q.x<q.z){float k=q.x;q.x=q.z;q.z=k;}if(q.y<q.z){float k=q.y;q.y=q.z;q.z=k;}
  q=q*2.15-float3(2.4,.95,.75);q.xy=rot(q.xy,.10+.16*sin(t*.13));scale*=2.15;
 }
 float shape=(length(q)-1.4)/scale;
 shape=max(shape,.72-min(length(p.xy),min(length(p.xz),length(p.yz))));
 float bounding=length(p)-2.9;
 return shape<floorD?float2(max(shape,bounding),1):float2(floorD,2);
}
float3 relic(float2 uv,float t){
 float3 ro=float3(6.*sin(t*.085),1.25+sin(t*.12),6.*cos(t*.085));
 float3 rd=camera(uv,ro,float3(0,-.2,0),.06*sin(t*.1));
 float dist=0,glow=0;float2 hit;float3 p;
 for(int i=0;i<100;i++){p=ro+rd*dist;hit=relicMap(p,t);glow+=exp(-abs(hit.x)*30.)*.006;if(hit.x<.0015*max(1.,dist)||dist>22.)break;dist+=hit.x*.75;}
 float3 c=sky(rd,t)*.5;
 if(dist<22.){
  float e=.004;float3 n=normalize(float3(relicMap(p+float3(e,0,0),t).x-relicMap(p-float3(e,0,0),t).x,relicMap(p+float3(0,e,0),t).x-relicMap(p-float3(0,e,0),t).x,relicMap(p+float3(0,0,e),t).x-relicMap(p-float3(0,0,e),t).x));
  float3 light=normalize(float3(-.6,.8,1)),ref=reflect(rd,n);
  float ao=clamp(relicMap(p+n*.12,t).x/.12,.18,1.);
  float fres=pow(1.-max(0.,dot(n,-rd)),3.);
  float diff=max(0.,dot(n,light));
  float3 metal=mix(float3(.035,.12,.17),float3(.9,.52,.20),smoothstep(-.3,.8,ref.y));
  c=metal*(.16+diff*.55)*ao;
  c+=pow(max(0.,dot(ref,light)),35.)*float3(2.4,1.9,1.4);
  c+=pow(max(0.,dot(ref,normalize(float3(1,.2,-1)))),16.)*float3(.1,1.5,2.);
  c+=fres*float3(.08,.5,.65)*ao;
  float circuits=pow(.5+.5*sin(p.y*18.+t*2.+sin(p.x*11.)*2.),18.);
  if(hit.y<1.5)c+=circuits*float3(.015,.7,1.1)*(.5+pulse(t)*.5);
  else{float lines=pow(max(0.,cos(p.x*2.)*cos(p.z*2.)),28.);c=float3(.01,.025,.035)+lines*float3(.02,.2,.26);c+=pow(max(0.,1.-length(p.xz)*.12),4.)*float3(.04,.17,.22);}
  c=mix(c,float3(.0006,.0012,.0025),1.-exp(-dist*.025));
 }
 c+=glow*float3(.02,.20,.27);return c;
}
float2 tunnelMap(float3 p,float t){
 float z=p.z; p.xy=rot(p.xy,z*.13+.25*sin(z*.23+t*.3));
 float angle=atan2(p.y,p.x);float sector=6.283185/8.;float a=fmod(angle+6.283185+sector*.5,sector)-sector*.5;
 float2 q=float2(cos(a),sin(a))*length(p.xy);
 float wall=3.0-q.x;
 float rib=max(abs(fmod(z+1000.,2.8)-1.4)-.07,2.82-q.x);
 float rail=length(float2(q.x-2.85,q.y))-.045;
 return float2(min(wall,min(rib,rail)),rib<wall?1:0);
}
float3 tunnel(float2 uv,float t){
 float speed=t*4.8;float3 ro=float3(.38*sin(t*.5),.3*cos(t*.4),speed);
 float3 rd=camera(uv,ro,ro+float3(.3*sin(t*.6),.25*cos(t*.8),5),t*.12);
 float dist=0,g=0;float3 p;float2 h;
 for(int i=0;i<80;i++){p=ro+rd*dist;h=tunnelMap(p,t);g+=exp(-abs(h.x)*35.)*.012;if(h.x<.002||dist>55.)break;dist+=max(.006,h.x*.72);}
 float3 c=float3(.006,.004,.025);
 if(dist<55.){
  float3 q=p;q.xy=rot(q.xy,p.z*.13+.25*sin(p.z*.23+t*.3));
  float angle=atan2(q.y,q.x);float a=fmod(angle+9.424778,.785398)-.392699;
  float rail=exp(-abs(sin(a)*length(q.xy))*45.);
  float ring=exp(-abs(fmod(p.z+1000.,2.8)-1.4)*30.);
  float cell=floor(p.z/2.8);float3 hue=mix(float3(.035,.55,1.5),float3(1.5,.04,.32),.5+.5*sin(cell*.6+t*.4));
  c=float3(.0012,.0018,.004)+hue*(rail*2.3+ring*.8);
  float panel=pow(max(0.,sin(p.z*8.)),32.)*step(.25,abs(a))*step(abs(a),.31);
  c+=panel*float3(.8,1.4,1.8);
  c*=exp(-dist*.035);c+=hue*.025*exp(-dist*.09);
 }
 c+=g*float3(.04,.008,.07);c+=float3(.12,.22,.48)*pow(max(0.,1.-length(uv)*.7),10.);
 return c*(.85+.15*pulse(t));
}
float3 star(float2 uv,float t){
 float3 ro=float3(0,0,6.0+.45*sin(t*.12));float3 rd=camera(uv,ro,float3(0),.15*sin(t*.11));
 float3 col=sky(rd,t);float radius=1.75*(1.-.7*smoothstep(13.,20.,t));
 float b=dot(ro,rd),c=dot(ro,ro)-radius*radius,disc=b*b-c;
 float closest=length(cross(ro,rd));
 float halo=exp(-max(0.,closest-radius)*3.2);
 col+=float3(.32,.08,.015)*halo;
 if(disc>0.){
  float3 p=ro+rd*(-b-sqrt(disc));float3 n=normalize(p);float3 q=p;q.xz=rot(q.xz,t*.16);
  float f=fbm(q*4.+float3(0,t*.18,0));float veins=pow(max(0.,1.-abs(sin(f*24.+q.y*2.-t*.6))),4.);
  col=mix(float3(.22,.012,.006),float3(1.4,.42,.045),f)+veins*float3(1.8,.85,.25);
  col*=.15+.85*max(0.,dot(n,normalize(float3(-2,1,1))));
  col+=pow(1.-max(0.,dot(n,-rd)),5.)*float3(1.4,.5,.08);
 }
 float2 p=uv;float r=length(p),a=atan2(p.y,p.x);
 float rays=pow(.5+.5*sin(a*37.+noise(float3(a*8,t*.3,r*5))*6.-t*.3),5.);
 float edge=radius*1.65/sqrt(dot(ro,ro)-radius*radius);
 col+=float3(1.,.22,.025)*rays*exp(-max(0.,r-edge)*12.)*smoothstep(edge-.025,edge+.035,r)*.65;
 for(int i=0;i<3;i++){
  float2 q=rot(p,t*.09+float(i)*1.0472);q.y/= .30+float(i)*.07;
  float ring=abs(length(q)-(.96+float(i)*.18));
  float arcs=pow(.5+.5*sin(atan2(q.y,q.x)*3.-t*.7+float(i)),2.);
  col+=float3(.08,.35,.55)*exp(-ring*190.)*arcs;
  col+=float3(.008,.04,.07)*exp(-ring*20.);
 }
 float shock=max(0.,t-20.)*.45;
 float wave=exp(-abs(r-shock)*65.)*exp(-max(0.,t-20.)*.45)*smoothstep(20.,20.3,t);
 col+=float3(.3,.7,1.2)*wave;
 return col;
}
// Five-column geometric alphabet, one bit per pixel. No font or texture files.
uint glyph(int c){switch(c){
case 65:return 0x118fe2e;
case 67:return 0x1e0843e;
case 68:return 0xf8c62f;
case 69:return 0x1f0bc3f;
case 70:return 0x10bc3f;
case 71:return 0xe8f43e;
case 72:return 0x118fe31;
case 73:return 0x1f2109f;
case 76:return 0x1f08421;
case 77:return 0x118d771;
case 78:return 0x11cd671;
case 79:return 0xe8c62e;
case 80:return 0x10be2f;
case 82:return 0x114be2f;
case 83:return 0xf8383e;
case 84:return 0x42109f;
case 85:return 0xe8c631;
case 86:return 0x454631;
case 88:return 0x1151151;
case 89:return 0x421151;
case 48:return 0xe9d72e;
case 49:return 0xe210c4;
case 50:return 0x1f0ba0f;
case 51:return 0xf83a0f;
case 52:return 0x847d29;
case 54:return 0xe8bc3e;
default:return 0;}}
float word(float2 p,constant char *s,int count,float spacing){
 float x=p.x+(float(count)*spacing-1.)*.5;int i=int(floor(x/spacing));if(i<0||i>=count)return 0;
 float2 q=float2(x-float(i)*spacing,p.y);if(any(q<0.)||q.x>=5.||q.y>=5.)return 0;
 int bit=int(floor(q.x))+int(floor(q.y))*5;return float((glyph(s[i])>>bit)&1);
}
fragment float4 fragmentMain(V in [[stage_in]],constant U& u [[buffer(0)]]){
 float t=u.time;float2 xy=in.position.xy;float2 uv=(2.*xy-u.size)/u.size.y;uv.y=-uv.y;
 float local=fmod(t,30.);int scene=min(3,int(t/30.));float3 c;
 if(scene==0)c=hole(uv,t);else if(scene==1)c=relic(uv,local);else if(scene==2)c=tunnel(uv,local);else c=star(uv,local);
 float vignette=1.-.24*pow(clamp(length(uv)*.65,0.,1.),2.);c*=vignette;
 // Filmic shoulder and a fine, animated grain.
 c=1.-exp(-c*1.35);c=pow(max(c,0.),float3(.4545));
 c+=(hash3(float3(xy,floor(t*30)))-.5)/160.;
 float fade=smoothstep(0.,2.,t)*(1.-smoothstep(116.,120.,t));
 float cut= smoothstep(0.,.65,local)*(1.-smoothstep(29.5,30.,local));
 c*=fade*cut;
 float2 logical=float2(uv.x,-uv.y);
 float title=(1.-smoothstep(7.,10.,t))*smoothstep(1.5,3.,t);
 float end=smoothstep(111.,114.,t)*(1.-smoothstep(117.,120.,t));
 float text=word(logical*36.+float2(0,2.5),"LACUNA",6,7.);
 c*=1.-.55*max(title,end);
 c=mix(c,float3(.86,.95,1.),text*max(title,end));
 float tag=word(logical*105.+float2(0,-16.),"A SIGNAL FROM THE OTHER SIDE",28,6.);
 c=mix(c,float3(.5,.7,.8),tag*title*.8);
 float credits=word(logical*90.+float2(0,-16.),"ARM64   CODE   LIGHT   SOUND",28,6.);
 c=mix(c,float3(.5,.7,.8),credits*end);
 // Quiet framing marks around the cinematic viewport.
 float2 frame=abs(uv);float line=step(abs(frame.y-.89),.001)*step(frame.x,.11);
 c+=line*float3(.12,.22,.27)*fade;
 if(abs(uv.y)>.94)c=float3(.002,.003,.006);
 return float4(clamp(c,0.,1.),1);
}
