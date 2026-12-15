#include <metal_stdlib>
using namespace metal;
struct U { float2 resolution; float time; float volume; };
struct V { float4 position [[position]]; float2 uv; };
vertex V vertexMain(uint id [[vertex_id]]) {
    float2 p=float2((id<<1)&2,id&2); return {float4(p*2-1,0,1),p};
}
constant float PI=3.14159265;
float hash(float n){return fract(sin(n*127.1)*43758.5453);}
float hash3(float3 p){return fract(sin(dot(p,float3(127.1,311.7,74.7)))*43758.5453);}
float noise(float3 p){float3 i=floor(p),f=fract(p); f=f*f*(3-2*f);return mix(mix(mix(hash3(i),hash3(i+float3(1,0,0)),f.x),mix(hash3(i+float3(0,1,0)),hash3(i+float3(1,1,0)),f.x),f.y),mix(mix(hash3(i+float3(0,0,1)),hash3(i+float3(1,0,1)),f.x),mix(hash3(i+float3(0,1,1)),hash3(i+1),f.x),f.y),f.z);}
float fbm(float3 p){float f=0,a=.5;for(int i=0;i<4;i++){f+=a*noise(p);p=p*2.03+13.1;a*=.5;}return f;}
float2 rot(float2 p,float a){float c=cos(a),s=sin(a);return float2(c*p.x-s*p.y,s*p.x+c*p.y);}
float3 palette(float x){return .5+.5*cos(6.28318*(float3(.02,.18,.32)+x));}
float3 sky(float3 rd,float t){
    float n=fbm(rd*5.5+float3(t*.008,0,0));
    float fil=pow(max(0.,1.-abs(rd.y+.2*sin(rd.x*3.))*2.),5.);
    float3 c=mix(float3(.025,.013,.055),float3(.035,.12,.17),n)*(.25+fil*1.6)*n;
    float2 env=float2(atan2(rd.z,rd.x)/PI,asin(clamp(rd.y,-1.,1.))/PI);
    for(int k=0;k<2;k++){
        float2 p=env*(k==0?float2(180,90):float2(320,160));float2 cell=floor(p),f=fract(p)-.5;
        float h=hash3(float3(cell,k));float star=exp(-dot(f,f)*(k==0?450.:650.))*step(.94,h);
        c+=star*(.3+hash3(float3(cell,27))*1.6)*mix(float3(.55,.72,1),float3(1,.75,.48),hash3(float3(cell,7)));
    }return c;
}
float3 camera(float2 uv,float3 ro,float3 target,float roll){float3 ww=normalize(target-ro),uu=normalize(cross(ww,float3(sin(roll),cos(roll),0))),vv=cross(uu,ww);return normalize(uv.x*uu+uv.y*vv+1.65*ww);}
float beat(float t){return exp(-fract(t*2.)*9.);}
float3 hole(float2 uv,float t){
    float a=.14*sin(t*.13);float3 ro=float3(0,3.8+sin(t*.12)*.75,-18.+1.8*sin(t*.08));
    float3 rd=camera(uv,ro,float3(0),a),p=ro,col=0;float trans=1.,stepLen=.115;
    for(int i=0;i<150;i++){
        float r=length(p); if(r<1.02){trans=0;break;} if(r>22.)break;
        float3 force=-p/(r*r*r);rd=normalize(rd+force*stepLen*1.65);p+=rd*stepLen;
        float rr=length(p.xz);float thickness=.025+.015*rr;
        float den=exp(-abs(p.y)/thickness)*smoothstep(1.45,1.9,rr)*exp(-rr*.26)*smoothstep(8.,6.,rr);
        if(den>.0001){
        float ang=atan2(p.z,p.x);float cloud=noise(float3(rr*3.5,ang*5.-t*1.5,rr*.2+t*.22));
        float bands=.5+.5*sin(rr*25.-t*1.7+cloud*4.);float heat=pow(1.8/max(rr,1.),.65);
        float3 hot=mix(float3(1.,.12,.025),float3(1.15,.85,.42),heat);
        float doppler=clamp(1.+rd.x*.8,.3,1.7);
        col+=trans*den*hot*(.7+cloud*2.5+bands*.35)*stepLen*1.7*doppler;
        trans*=exp(-den*stepLen*1.4);
        }
        float photon=exp(-abs(r-1.42)*28.);col+=float3(1,.52,.16)*photon*.012;
        stepLen=clamp(r*.055,.045,.36);
    }
    col+=sky(rd,t)*trans;
    float flare=pow(max(0.,1.-abs(uv.y+.04)*15.),14.)*exp(-abs(uv.x)*2.8);
    col+=float3(.25,.095,.025)*flare;
    return col;
}
float2 cathedralMap(float3 p,float t){
    p.xy=rot(p.xy,.1*sin(p.z*.15+t*.12));
    float3 cell=p;cell.z=fmod(p.z+3000.,6.)-3.;
    float angle=atan2(cell.y,cell.x),rad=length(cell.xy);
    float sector=2.*PI/10.;angle=fmod(angle+PI+sector*.5,sector)-sector*.5;
    cell.xy=float2(cos(angle),sin(angle))*rad;
    float pillar=length(cell.xy-float2(4.3,0))-.17;
    float ribs=max(abs(length(p.xy)-4.5)-.10,abs(cell.z)-.11);
    float3 q=float3(cell.x-4.1,cell.y,cell.z);
    float arch=length(float2(length(q.yz)-2.5,q.x))-.075;
    float braid=length(float2(rad-4.12,sin(atan2(p.y,p.x)*5.+p.z*.8)*.55))-.045;
    float2 res=float2(min(min(min(pillar,ribs),arch),braid),1);
    float3 k=p;k.z=fmod(k.z+3000.,3.)-1.5;
    float rail=length(float2(length(k.xy)-3.4,k.z))-.025;
    if(rail<res.x)res=float2(rail,2);
    return res;
}
float3 cathedral(float2 uv,float t){
    float speed=(t-32.)*1.5;float3 ro=float3(.35*sin(t*.22),.35*cos(t*.17),speed);
    float3 rd=camera(uv,ro,ro+float3(.3*sin(t*.12),.2*cos(t*.18),3),.15*sin(t*.1));
    float3 col=0;float dist=0;float2 hit;float3 p;
    for(int i=0;i<100;i++){
        p=ro+rd*dist;hit=cathedralMap(p,t);float d=max(hit.x,.007);
        float glow=exp(-abs(length(p.xy)-3.4)*25.)*exp(-abs(fmod(p.z+3000.,3.)-1.5)*25.);
        col+=float3(.08,.7,1.3)*glow*.016*(1.+beat(t)*.5);
        if(hit.x<.006||dist>55.)break;dist+=d*.85;
    }
    if(dist<55. && hit.x<.012){
        float2 e=float2(.008,0);float3 n=normalize(float3(cathedralMap(p+e.xyy,t).x-cathedralMap(p-e.xyy,t).x,cathedralMap(p+e.yxy,t).x-cathedralMap(p-e.yxy,t).x,cathedralMap(p+e.yyx,t).x-cathedralMap(p-e.yyx,t).x));
        float lit=.15+.85*abs(dot(n,normalize(float3(-.6,.8,-.4))));
        float3 mat=hit.y>1.5?float3(.05,.7,1.6):float3(.20,.15,.10);
        float fres=pow(1.-abs(dot(n,-rd)),3.);
        col+=(mat*lit+float3(.12,.22,.28)*fres)*exp(-dist*.045);
    }
    float2 q=uv-float2(.04*sin(t*.2),.03*cos(t*.2));
    float sun=exp(-length(q)*24.);col+=float3(.12,.6,1.)*sun*2.;
    col+=float3(.035,.09,.13)*exp(-length(q)*2.);
    return col;
}
float2 relicMap(float3 p,float t){
    p.xz=rot(p.xz,t*.21);p.xy=rot(p.xy,.3*sin(t*.2));
    float3 q=p*1.3;
    for(int i=0;i<4;i++){q=abs(q);if(q.x<q.y){float z=q.x;q.x=q.y;q.y=z;}if(q.x<q.z){float z=q.x;q.x=q.z;q.z=z;}if(q.y<q.z){float z=q.y;q.y=q.z;q.z=z;}q=q*1.65-float3(1.25,1.05,.85);q.xy=rot(q.xy,.28+.08*sin(t*.18));}
    float crystal=(dot(abs(q),float3(.57735))-.52)/9.636;
    float ring=length(float2(length(p.xz)-2.75,p.y))-.032;
    float ring2=length(float2(length(p.xy)-3.05,p.z))-.018;
    return crystal<min(ring,ring2)?float2(crystal,1):float2(min(ring,ring2),2);
}
float3 relic(float2 uv,float t){
    float3 ro=float3(10.2*sin(t*.08),1.8*sin(t*.14),10.2*cos(t*.08));
    float3 rd=camera(uv,ro,float3(0),.09*sin(t*.14));float3 col=sky(rd,t)*.65,p;float d=0.;float2 h;
    for(int i=0;i<95;i++){
        p=ro+rd*d;h=relicMap(p,t);
        col+=float3(.16,.045,.4)*.0018/(.04+abs(h.x))*exp(-d*.15);
        if(h.x<.003||d>18.)break;d+=max(h.x*.7,.003);
    }
    if(d<18. && h.x<.006){
        float2 e=float2(.004,0);float3 n=normalize(float3(relicMap(p+e.xyy,t).x-relicMap(p-e.xyy,t).x,relicMap(p+e.yxy,t).x-relicMap(p-e.yxy,t).x,relicMap(p+e.yyx,t).x-relicMap(p-e.yyx,t).x));
        float fres=pow(1.-abs(dot(n,-rd)),2.5);float diff=max(0.,dot(n,normalize(float3(-1,2,3))));
        float3 r=reflect(rd,n);float3 metal=mix(float3(.08,.04,.16),float3(.65,.39,.2),diff);
        float ao=1.;for(int i=1;i<=3;i++){float d0=float(i)*.09;ao-=max(0.,d0-relicMap(p+n*d0,t).x)*(.6/float(i));}ao=clamp(ao,.3,1.);
        float spec=pow(max(0.,dot(r,normalize(float3(-1,2,3)))),30.);
        col=col*.25+(metal*(.12+diff*.7)+sky(r,t))*ao+fres*float3(.18,.4,.8)+float3(1.,.75,.4)*spec;
        float veins=pow(.5+.5*sin(dot(p,float3(13,17,11))+noise(p*6.)*7.),24.);
        col+=h.y>1.5?float3(1.8,.55,.12)*(1.+beat(t)*.5):float3(.3,.06,.65)*veins*(.5+beat(t));
    }
    return col;
}
float3 nova(float2 uv,float t){
    float local=t-96.;float3 ro=float3(0,0,-6.5);float3 rd=camera(uv,ro,float3(0),local*.025);
    float3 col=sky(rd,t);float expansion=smoothstep(5.,25.,local);float radius=1.1+expansion*1.3;
    float2 q=rot(uv,local*.08);float ang=atan2(q.y,q.x),rad=length(q);
    float disk=exp(-abs(rad-(.28+expansion*.25))*38.);
    float rays=pow(.5+.5*sin(ang*32.+sin(ang*7.+local)*2.-local*.9),8.);
    float halo=exp(-rad*4.)*(.25+rays*.6);
    col+=float3(.5,.08,.8)*halo;
    float b=dot(ro,rd),c=dot(ro,ro)-radius*radius,h=b*b-c;
    if(h>0.){
        float near=-b-sqrt(h);float3 p=ro+rd*near;float3 n=normalize(p);float3 s=p;s.xy=rot(s.xy,t*.15);s.yz=rot(s.yz,t*.08);
        float v=fbm(s*4.+float3(0,0,t*.4));float v2=noise(s*18.+v*5.-t*.7);
        float cracks=pow(max(0.,1.-abs(v-.48)*13.),3.);
        float rim=pow(1.-max(0.,dot(n,-rd)),3.);
        col=mix(float3(.035,.008,.055),float3(.35,.03,.12),v)*(.4+v2)+cracks*float3(1.7,.45,.08)*(1.+beat(t)*.3)+rim*float3(.3,.15,1.5)*2.;
    }
    col+=float3(1.,.33,.06)*disk*(.6+expansion);
    float ring=exp(-abs(rad-(.33+max(0.,local-16.)*.11))*90.)*smoothstep(15.,18.,local);
    col+=float3(.4,.7,1.2)*ring;
    return col;
}
fragment float4 sceneMain(V v [[stage_in]],constant U& u [[buffer(0)]]){
    float2 uv=(v.uv-.5)*float2(u.resolution.x/u.resolution.y,1.);
    float t=u.time;float3 col;
    if(v.uv.y<.115||v.uv.y>.885)return float4(0,0,0,1);
    if(t<32.)col=hole(uv*1.4,t);else if(t<64.)col=cathedral(uv,t);else if(t<96.)col=relic(uv,t);else col=nova(uv,t);
    float cut=min(min(abs(t-32.),abs(t-64.)),abs(t-96.));
    col*=smoothstep(0.,.65,cut)*smoothstep(0.,3.,t)*(1.-smoothstep(122.,128.,t));
    return float4(min(col,float3(12.)),1);
}
// Five by seven original terminal alphabet, packed by rows.
constant ulong glyphs[]={0x3a31fc631ul,0x7a31f463eul,0x3e108420ful,0x7a318c63eul,0x7e10f421ful,0x7e10f4210ul,0x3e10bc62ful,0x4631fc631ul,0x38842108eul,0x1c4210a4cul,0x4654c5251ul,0x42108421ful,0x4775ac631ul,0x4739ace71ul,0x3a318c62eul,0x7a31f4210ul,0x3a318d64dul,0x7a31f5251ul,0x3e107043eul,0x7c8421084ul,0x46318c62eul,0x46318c544ul,0x4631ad771ul,0x462a22a31ul,0x462a21084ul,0x7c222221ful,0x3a33ae62eul,0x11842108eul,0x3a211111ful,0x78217043eul,0x8ca97c42ul,0x7e10f043eul,0x3a10f462eul,0x7c2222108ul,0x3a317462eul,0x3a317842eul,0x42222210ul,0xf8000ul,0xc6ul};
ulong glyph(int ch){if(ch>=65&&ch<=90)return glyphs[ch-65];if(ch>=48&&ch<=57)return glyphs[26+ch-48];if(ch==47)return glyphs[36];if(ch==45)return glyphs[37];if(ch==46)return glyphs[38];return 0ul;}
float textLine(float2 px,constant char *s,float2 origin,float scale,float spacing){
    float2 p=(px-origin)/scale;int index=int(floor(p.x/spacing));if(p.x<0||p.y<0||p.y>=7)return 0.;
    int len=0;while(s[len])len++;if(index>=len)return 0.;float2 f=float2(p.x-float(index)*spacing,p.y);if(f.x>=5)return 0.;
    int x=int(floor(f.x)),y=int(floor(f.y));ulong mask=glyph(s[index]);ulong bit=(mask>>uint((6-y)*5+4-x))&1ul;
    float2 a=abs(fract(f)-.5);return float(bit)*(1.-smoothstep(.38,.51,max(a.x,a.y)));
}
float titleGlyph(float2 p,int letter){
    // Thin geometric title, rendered as analytic line segments.
    float d=100.;float2 a,b;
    for(int j=0;j<5;j++){
        bool on=true;
        if(letter==0){a=j==0?float2(0,0):float2(0,1);b=j==0?float2(0,1):float2(.6,1);on=j<2;}
        else if(letter==1){a=j==0?float2(0,1):j==1?float2(.3,0):float2(.14,.58);b=j==0?float2(.3,0):j==1?float2(.6,1):float2(.46,.58);on=j<3;}
        else if(letter==2){a=j==0?float2(.6,0):j==1?float2(0,0):float2(0,1);b=j==0?float2(0,0):j==1?float2(0,1):float2(.6,1);on=j<3;}
        else if(letter==3){a=j==0?float2(0,0):j==1?float2(0,1):float2(.6,1);b=j==0?float2(0,1):j==1?float2(.6,1):float2(.6,0);on=j<3;}
        else{a=j==0?float2(0,1):j==1?float2(0,0):float2(.6,1);b=j==0?float2(0,0):j==1?float2(.6,1):float2(.6,0);on=j<3;}
        float2 pa=p-a,ba=b-a;float dd=length(pa-ba*clamp(dot(pa,ba)/dot(ba,ba),0.,1.));if(on)d=min(d,dd);
    }return 1.-smoothstep(.008,.025,d);
}
fragment float4 postMain(V v [[stage_in]],constant U& u [[buffer(0)]],texture2d<float> tex [[texture(0)]]){
    constexpr sampler samp(coord::normalized,address::clamp_to_edge,filter::linear);
    float2 uv=v.uv;float2 px=float2(uv.x,1.-uv.y)*u.resolution;
    float2 off=(uv-.5)*.0015;float3 col=tex.sample(samp,uv).rgb;
    col.r=tex.sample(samp,uv+off).r;col.b=tex.sample(samp,uv-off).b;
    float3 bloom=0.;for(int i=0;i<12;i++){float a=float(i)*2.39996;float2 delta=float2(cos(a),sin(a))*(.003+float(i)*.0018);bloom+=max(tex.sample(samp,uv+delta).rgb-.65,0.);}
    col+=bloom*.07;
    col*=1.-.4*pow(length((uv-.5)*float2(1.1,.8)),1.5);
    col=(col*(2.51*col+.03))/(col*(2.43*col+.59)+.14);col=pow(clamp(col,0.,1.),float3(.4545));
    col+=(hash3(float3(px,u.time*60.))-.5)*.018;
    float bar=step(.12,uv.y)*step(uv.y,.88);col*=bar;
    float2 logical=px*(1440./u.resolution.x);float height=u.resolution.y*1440./u.resolution.x;
    float header=textLine(logical,"L A C U N A",float2(54,36),1.4,6.);
    header+=textLine(logical,"REALTIME / ARM64 / 64K",float2(1115,36),1.2,6.);
    col+=float3(.35,.46,.53)*header;
    int chapter=min(3,int(u.time/32.));float label=0.;float y=height-52.;
    if(chapter==0)label=textLine(logical,"01 / EVENT HORIZON",float2(54,y),1.5,6.);
    if(chapter==1)label=textLine(logical,"02 / THE INFINITE MACHINE",float2(54,y),1.5,6.);
    if(chapter==2)label=textLine(logical,"03 / A MEMORY OF MATTER",float2(54,y),1.5,6.);
    if(chapter==3)label=textLine(logical,"04 / EVERYTHING BEGINS AGAIN",float2(54,y),1.5,6.);
    col+=float3(.6,.7,.74)*label;
    float progress=step(54.,logical.x)*step(logical.x,1386.)*(1.-smoothstep(.6,1.7,abs(logical.y-(height-22.))));
    col+=progress*mix(float3(.055,.08,.09),float3(.8,.35,.13),step(logical.x,54.+1332.*clamp(u.time/128.,0.,1.)));
    float show=(smoothstep(2.,4.,u.time)*(1.-smoothstep(8.,11.,u.time))+smoothstep(113.,117.,u.time)*(1.-smoothstep(125.,128.,u.time)));
    if(show>.001){
        float2 p=(logical-float2(398.,height*.48))/90.;int k=int(floor(p.x/1.2));float x=p.x-float(k)*1.2;
        float title=0.;if(k>=0&&k<6){int c=k==0?0:k==1||k==5?1:k==2?2:k==3?3:4;title=titleGlyph(float2(x,p.y),c);}
        col=mix(col,col*.3,show*.65*exp(-abs(p.y-.5)*1.3));col+=float3(.85,.89,.92)*title*show;
        col+=textLine(logical,"A SMALL EXECUTABLE. AN IMPOSSIBLE UNIVERSE.",float2(511.,height*.48+120.),1.4,7.)*show*.75;
    }
    col*=1.-smoothstep(127.,128.,u.time);
    return float4(col,1);
}
