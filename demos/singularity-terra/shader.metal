#include <metal_stdlib>
using namespace metal;
struct V { float4 p [[position]]; float2 uv; };
vertex V vertexMain(uint id [[vertex_id]]) { float2 p=float2((id<<1)&2,id&2); return {float4(p*2.-1.,0,1),p}; }
struct U { float2 res; float time; };
float hash(float n){return fract(sin(n*127.1)*43758.5453);}
float2 rot(float2 p,float a){float c=cos(a),s=sin(a);return float2(c*p.x-s*p.y,s*p.x+c*p.y);}
float box(float3 p,float3 b){float3 q=abs(p)-b;return length(max(q,0.))+min(max(q.x,max(q.y,q.z)),0.);}
float scene(float3 p,float t,int mode){
 if(mode==0){p.z+=t*5.; float a=p.z*.12; p.xy=rot(p.xy,a); float2 q=abs(p.xy); float tunnel=4.-length(p.xy); float ribs=length(float2(length(p.xy)-3.85, sin(p.z*1.35)*.45))-.09; float bars=box(float3(q.x-2.7,q.y-2.7, sin(p.z*.65)*.7),float3(.08,.08,.28)); return min(tunnel,min(ribs,bars));}
 if(mode==1){p.z+=t*2.7; p.xz=rot(p.xz,.22*sin(t*.2)); float3 q=p; q.xz=abs(fmod(q.xz+3.,6.)-3.); float tower=box(float3(q.x,p.y+1.6,q.z),float3(.6,2.4,.6)); float ground=p.y+4.; return min(tower,ground);}
 p.xy=rot(p.xy,t*.15); p.xz=rot(p.xz,t*.11); float3 q=p; float scale=1.; float d=1e3; for(int i=0;i<5;i++){q=abs(q)-float3(1.05,.85,.7); q.xy=rot(q.xy,.62); q.xz=rot(q.xz,.48); float b=box(q,float3(.5,.5,.5))/scale; d=min(d,b); q*=1.8; scale*=1.8;} return d;
}
float3 normal(float3 p,float t,int mode){float2 e=float2(.002,0);return normalize(float3(scene(p+e.xyy,t,mode)-scene(p-e.xyy,t,mode),scene(p+e.yxy,t,mode)-scene(p-e.yxy,t,mode),scene(p+e.yyx,t,mode)-scene(p-e.yyx,t,mode)));}
float3 palette(float x){return .5+.5*cos(6.28318*(float3(.03,.34,.64)+x));}
fragment float4 fragmentMain(V in [[stage_in]],constant U& u [[buffer(0)]]){
 float2 uv=(in.uv-.5)*float2(u.res.x/u.res.y,1.); uv.y=-uv.y; float t=u.time; float phase=fmod(t,96.); int mode=phase<28.?0:(phase<58.?1:2); float3 col=float3(.002,.003,.012); float beat=pow(max(0.,sin(t*3.14159265*2.)),12.);
 float3 ro,rd;
 if(mode==0){ro=float3(.22*sin(t*.4),.15*cos(t*.3),0);rd=normalize(float3(uv*1.1,1.)); rd.xy=rot(rd.xy,.12*sin(t*.35));}
 else if(mode==1){ro=float3(0,1.4,0); rd=normalize(float3(uv.x,uv.y-.1,1.)); rd.yz=rot(rd.yz,-.12);}
 else{ro=float3(0,0,-6.); rd=normalize(float3(uv*1.05,1.));}
 float dist=0.,glow=0.; float3 p=ro; bool hit=false;
 for(int i=0;i<90;i++){p=ro+rd*dist; float d=scene(p,t,mode); glow+=.012/(.04+abs(d)); if(d<.003){hit=true;break;} dist+=clamp(d*.72,.015,1.); if(dist>45.)break;}
 float3 accent=mode==0?float3(.03,.75,1.):(mode==1?float3(1.,.12,.32):float3(.45,.16,1.));
 if(hit){float3 n=normal(p,t,mode);float dif=max(0.,dot(n,normalize(float3(-.6,.8,-.4))));float fres=pow(1.-abs(dot(n,rd)),3.);float fog=exp(-dist*.055); float grid=pow(max(0.,cos(p.z*4.)*cos(p.y*4.)),30.); col+=(.06+dif*.45)*accent*fog+fres*accent*.7*fog+grid*accent*.25*fog;}
 col+=accent*glow*.009;
 // A spectral horizon, stars and scanline grain give each scene depth.
 float2 st=floor((uv+float2(2.,1.))*180.); float star=step(.9978,hash(st.x+st.y*371.)); col+=star*(.3+.7*hash(st.x*9.+st.y))*float3(.65,.8,1.);
 if(mode==1){float sun=length((uv-float2(0.,.05))*float2(1.,1.4)); col+=float3(1.,.14,.25)*.025/(.025+abs(sun-.24)); col+=float3(.7,.1,.25)*exp(-sun*4.)*.2;}
 if(mode==2){float r=length(uv); float ring=abs(r-(.3+.03*sin(t)));col+=palette(t*.025+r)*.012/(.012+ring)*.45;}
 float vign=smoothstep(1.15,.18,length(uv)); col*=vign; col+=accent*beat*.035; col=1.-exp(-col*1.35); col*=.97+.03*sin(in.p.y*1.7); col+= (hash(dot(in.p.xy,float2(1.,57.))+floor(t*30.))-.5)*.025;
 float fade=smoothstep(0.,2.,phase)*(1.-smoothstep(93.,96.,phase)); col*=fade;
 return float4(col,1.);
}
