#include <metal_stdlib>
using namespace metal;
constant float PI=3.14159265359, TAU=6.28318530718;
struct Uniform { float2 size; float t; float unused; };
vertex float4 triangle(uint id [[vertex_id]]) {
    return float4(id == 1 ? 3. : -1., id == 2 ? 3. : -1., 0, 1);
}
float sq(float x) { return x*x; }
float hash(float n) { return fract(sin(n*1.1337)*43758.546875); }
float hash2(float2 p) {
    float3 q=fract(p.xyx*float3(.1031,.1030,.0973));
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
float noise(float2 p) {
    float2 i=floor(p), f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(hash2(i),hash2(i+float2(1,0)),f.x),
               mix(hash2(i+float2(0,1)),hash2(i+1.),f.x),f.y);
}
float fb(float2 p) {
    float a=0, w=.53;
    for(int i=0;i<5;i++){
        a+=w*noise(p);
        p=float2(.81*p.x-.59*p.y,.59*p.x+.81*p.y)*2.12+9.3;
        w*=.49;
    }
    return a;
}
float2 rot(float2 p,float a) {
    float s=sin(a), c=cos(a);
    return float2(c*p.x-s*p.y,s*p.x+c*p.y);
}
float atanp(float2 p) { return atan2(p.y,p.x); }
float glow(float x,float width) { return exp(-abs(x)/width); }
float line(float x,float width) { return 1.-smoothstep(width,width+.002,abs(x)); }
float3 ray(float2 p,float3 ro,float3 target,float lens) {
    float3 f=normalize(target-ro), r=normalize(cross(f,float3(0,1,0)));
    return normalize(f*lens+r*p.x+cross(r,f)*p.y);
}
float stars(float2 uv, float k) {
    float2 z=uv*k, i=floor(z), f=fract(z)-.5;
    float h=hash2(i);
    f-=float2(hash2(i+4.),hash2(i-7.))*.66-.33;
    return sq(max(1.-length(f)/(.065+.13*sq(h)),0.))*smoothstep(.76,1.,h);
}
float3 sky(float2 p,float t,float3 mood) {
    float cloud=fb(p*2.9+float2(t*.012,0));
    float duct=exp(-2.3*abs(p.y-.20*sin(p.x*3.1)-.37));
    float3 c=mood*(.135+.24*duct*cloud+1.25*sq(max(cloud-.34,0.))*duct);
    c+=stars(p,78.)*.65+stars(p+.013,143.)*.38;
    c+=float3(.52,.67,1.)*stars(p+.211,31.)*.4;
    return c;
}
float3 eclipse(float2 uv,float t,float beat) {
    float2 p=(uv-float2(.03*sin(t*.17),.085))*(1.12-.015*t);
    float r=length(p), a=atanp(p);
    float R=.405, d=r-R;
    float2 q=rot(p,-.29);
    float polar=fb(float2(cos(a),sin(a))*float2(4,4)+.06*t);
    float3 c=sky(uv+float2(t*.006,0),t,float3(.032,.077,.14));
    float limb=.35+.65*sq(.5+.5*sin(a+.79));
    float wind=fb(float2(cos(a),sin(a))*5.2+float2(d*14.,-.07*t));
    float rays=pow(max(0.,wind),3.)*exp(-max(0.,d)*13.);
    float spikes=pow(.5+.5*sin(a*37.+9.*polar+d*18.),11.)*exp(-max(0.,d)*27.);
    float3 fire=mix(float3(.82,.091,.022),float3(1.,.51,.19),polar);
    c+=fire*limb*(.17*glow(d,.093)+1.2*rays+spikes*.15+1.35*glow(d,.012+wind*.01));
    c+=float3(1.,.65,.32)*1.3*glow(d-.0008,.0016)*limb;
    if(r<R) {
        float z=sqrt(max(0.,1.-sq(r/R)));
        float3 n=float3(p/R,z);
        float2 s=float2(atan2(n.x,n.z)+t*.11,asin(n.y))*3.9;
        float detail=fb(s+2.*fb(s*.95));
        float vein=glow(fb(s*2.66)-.5,.025);
        float lit=sq(max(dot(n,normalize(float3(-.5,.66,-.32))),0.));
        float rim=pow(1.-z,8.);
        c=float3(.006,.013,.024)+(.17+.85*detail)*lit*float3(.073,.25,.35);
        c+=vein*lit*.09*float3(.12,.81,1.)+rim*fire*.31*limb;
    }
    float ellipse=length(float2(q.x,q.y*4.4));
    float ringGate=smoothstep(.48,.57,ellipse)*(1.-smoothstep(.81,.87,ellipse));
    float ringTex=.24+.76*sq(.5+.5*sin(ellipse*358.+9.*fb(float2(ellipse*118.,a))));
    float ring=ringGate*ringTex*(.3+.7*sq(sin(a+.42)))*(.3+.7*noise(float2(a*9.+t*.08,ellipse*33.)));
    float thin=glow(ellipse-.696,.002)*.14+glow(ellipse-.782,.0018)*.16;
    float orbit=line(length(rot(p,.38)*float2(1.,2.05))-.77,.0005);
    float moon=length(uv-float2(-.652+.022*t,.268));
    c+=float3(.66,.34,.19)*(.52*ring+thin)*((r>R||q.y<0.)?1.:0.);
    c+=orbit*.07*float3(.19,.62,1.)*smoothstep(R,R+.03,r);
    c+=glow(moon-.012,.0017)*float3(.72,.49,.32)*.37+glow(moon,.037)*.038;
    return c*(.85+.18*beat);
}

float box(float3 p,float3 b) {
    float3 d=abs(p)-b;
    return length(max(d,0.))+min(max(d.x,max(d.y,d.z)),0.);
}
float shell(float3 p,float r,float w,float h) {
    return length(max(float2(abs(length(p.xy)-r)-w,abs(p.z)-h),0.))
        +min(max(abs(length(p.xy)-r)-w,abs(p.z)-h),0.);
}
float2 engineMap(float3 p,float t) {
    float cell=floor((p.z+3.6)/7.2);
    float3 q=float3(rot(p.xy,.15*cell+sin(t*.19+cell)*.24),p.z-7.2*cell);
    float sector=(floor(atanp(q.xy)/(TAU/8.)+.5))*(TAU/8.);
    float2 f=rot(q.xy,-sector);
    float3 b=float3(f.x,f.y,q.z);
    float d=box(b-float3(3.52,0,0),float3(.63,.39,.62))-.11;
    float rim=shell(q,4.27,.20,.43)-.08;
    float brace=box(float3(rot(f-float2(4.02,0),.57),q.z-.74),float3(.83,.22,.21))-.073;
    float hoop=shell(float3(q.xy,q.z+2.01),4.5,.16,.12)-.06;
    float pipe=length(f-float2(4.66,.47))-.132;
    float wall=5.02-length(p.xy)+.07*sin(p.z*8.);
    float ringLight=shell(float3(q.xy,q.z+.63),4.23,.035,.055)-.014;
    float led=box(b-float3(3.19,0,-.685),float3(.29,.215,.024))-.039;
    float channels=length(f-float2(4.66,-.47))-.038;
    float solid=min(min(d,brace),min(min(rim,hoop),min(pipe,wall)));
    float light=min(ringLight,channels);
    return led<min(solid,light)?float2(led,2.):light<solid?float2(light,1.):float2(solid,.2+step(rim,d)*.13+step(wall,solid)*.13);
}
float3 engine(float2 uv,float t,float beat) {
    float shot=t-15.;
    float z=shot*3.4+shot*shot*.012;
    float3 ro=float3(1.13*sin(shot*.27),.68*cos(shot*.22),z);
    float3 dr=ray(rot(uv,.29*sin(shot*.28)),ro,float3(.9*sin(shot*.44+1.),.61*sin(shot*.44),z+8.),1.07);
    float travel=.08, id=0., fog=0., warm=0.;
    float3 p=ro;
    for(int i=0;i<100;i++){
        p=ro+travel*dr;
        float2 res=engineMap(p,t);
        id=res.y;
        if(res.x < .0025+.0004*travel || travel>54.) break;
        float cell=fract((p.z+.64)/7.2+.5)-.5;
        float halo=glow(length(p.xy)-4.21,.29)*glow(cell,.054);
        fog+=halo*.010/(.8+travel*.066);
        warm+=glow(length(p.xy)-3.4,.15)*glow(cell,.046)*.018*(.5+.5*beat);
        travel+=res.x*.83;
    }
    float3 color=float3(.006,.022,.032);
    if(travel<54.) {
        float d=engineMap(p,t).x;
        float e=.004;
        float3 n=normalize(d-float3(engineMap(p-float3(e,0,0),t).x,
                                   engineMap(p-float3(0,e,0),t).x,
                                   engineMap(p-float3(0,0,e),t).x));
        float3 l=normalize(float3(-p.x,-p.y,3.8));
        float3 b=normalize(float3(.78,-.57,-.3));
        float diffuse=max(0.,dot(n,l));
        float rim=pow(1.-max(0.,dot(n,-dr)),3.);
        float spec=pow(max(0.,dot(reflect(dr,n),l)),28.);
        float spec2=pow(max(0.,dot(reflect(dr,n),b)),13.);
        float rough=fb(p.xz*float2(12.,18.)+p.y*4.);
        float panel=.35+.65*smoothstep(.05,.13,fract(p.z*2.+n.y*.38));
        float3 steel=mix(float3(.025,.069,.086),float3(.205,.107,.049),smoothstep(.265,.33,id));
        color=steel*(.32+diffuse*1.7)*(.55+.75*rough)*panel;
        color+=float3(.14,.66,.8)*spec*.73+float3(1.,.35,.095)*spec2*.47;
        color+=rim*float3(.048,.15,.19)*(.7+.4*beat);
        if(id>.8) color=id>1.5?float3(2.4,.53,.105)*(.66+beat*.55):float3(.15,1.58,2.2);
        color=mix(color,float3(.013,.085,.12),1.-exp(-travel*.036));
    }
    color+=fog*float3(.09,.69,1.2)+warm*float3(1.2,.43,.115);
    float spire=glow(length(uv-float2(.021*sin(t*2.6),.015)) ,.104);
    return color+spire*float3(.081,.29,.31);
}

float height(float2 p) {
    float2 q=p*float2(.094,.071);
    float bank=smoothstep(1.1,8.7,abs(p.x-2.*sin(p.y*.058)));
    float ridge=1.-abs(noise(q*2.4+.16*noise(q*5.))-.5)*2.;
    float rough=sq(noise(q)*1.2);
    return -.77+bank*(4.4*rough+1.6*sq(ridge))+noise(p*.49)*.13;
}
float3 basin(float2 uv,float t,float beat) {
    float tt=t-33.75, z=tt*3.15;
    float3 ro=float3(1.28*sin(tt*.31),2.64+.65*sin(tt*.19),z);
    float3 rd=ray(rot(uv,-.11+.10*sin(tt*.21)),ro,ro+float3(.35*sin(tt*.2),-.17,4.),1.48);
    float2 sunPos=float2(.49-.021*tt,.29+.16*sin(tt*.07));
    float2 s=uv-sunPos;
    float d=length(s), ss=.24+.03*sin(tt*.17);
    float3 c=sky(uv+float2(.21,0),t,float3(.25,.054,.083));
    float haze=glow(rd.y-.012,.107);
    c+=haze*float3(.219,.062,.032);
    c+=glow(d-ss,.057)*float3(.68,.178,.044)*.57+glow(d-ss,.006)*float3(1.5,.43,.12)*.7;
    if(d<ss) {
        float scan=.75+.25*smoothstep(-.52,.04,sin((uv.y+.3)*260.));
        c=mix(c,float3(.85,.22,.065)*scan,smoothstep(0.,.079,s.y+ss));
        c+=smoothstep(.75,1.,d/ss)*float3(.19,.055,.01);
    }
    float3 p=ro;
    float tr=.1, y=0.;
    for(int i=0;i<130;i++){
        p=ro+rd*tr;
        y=p.y-height(p.xz);
        if(y<.027||tr>99.)break;
        tr+=max(.052,y*.57+tr*.005);
    }
    if(y<.035 && tr<99.) {
        float e=.069, h=height(p.xz);
        float3 n=normalize(float3(h-height(p.xz+float2(e,0)),e,h-height(p.xz+float2(0,e))));
        float3 r=reflect(rd,n);
        float diffuse=max(0.,dot(n,normalize(float3(.7,.44,.47))));
        float spec=pow(max(0.,dot(r,normalize(float3(.7,.25,.44)))),10.);
        float rough=fb(p.xz*2.3);
        float plates=noise(p.xz*float2(2.2,1.2)+rough*2.)*noise(p.xz*.6);
        float bank=p.x-2.*sin(p.z*.058);
        float river=bank-.48*sin(p.z*.36)-.36*sin(p.z*.93+1.);
        float fissure=fb(p.xz*.69+1.6*noise(p.xz*.21))-.50;
        float stream=glow(river,.41)+glow(river-1.6-.42*sin(p.z*.33),.17)*.72;
        float cracks=glow(fissure,.035)*(1.-smoothstep(.72,2.1,abs(bank)));
        float3 ground=float3(.044,.018,.026)*(.48+1.8*diffuse)*(.4+plates*2.5);
        ground+=spec*float3(.26,.061,.032)*.27;
        float flow=(stream*.95+cracks*.58)*(.45+.8*noise(p.xz*2.+float2(0,t*3.)));
        ground+=float3(1.72,.23,.033)*sq(flow)*(.67+.54*beat);
        ground+=float3(.26,.051,.035)*glow(bank,.84)*.34;
        c=mix(float3(.21,.045,.036)+.32*c,ground,exp(-tr*.031));
    }
    float2 a=uv*float2(1.,1.4);
    for(int i=0;i<3;i++){
        float f=float(i);
        float2 v=fract(a*float2(4.+f,2.+f)+float2(tt*(.13+f*.08),-tt*(.28+f*.09)))-.5;
        float h=hash2(floor(a*float2(4.+f,2.+f)+float2(tt*(.13+f*.08),-tt*(.28+f*.09))));
        c+=glow(length(v*float2(1.,.45)),.018)*step(.81,h)*float3(.68,.22,.077)*.6;
    }
    return c;
}

float2 sculptureMap(float3 p,float t) {
    float a=atanp(p.xz), r=length(p.xz);
    float2 q=float2(r-1.30,p.y);
    q=rot(q,a*3.+t*.28);
    float3 k=float3(q,0.);
    float wing=box(float3(abs(q.x)-.27,q.y,0.),float3(.24,.072,1.))-.046;
    float rim=length(float2(abs(q.x)-.51,q.y))-.032;
    float ribbon=box(k,float3(.081,.344,1.))-.032;
    float filament=length(float2(q.x,abs(q.y)-.356))-.023;
    float orb=length(p)-.42;
    float cage=length(float2(length(p.xy)-.746,p.z))-.018;
    float cage2=length(float2(length(p.yz)-.747,p.x))-.019;
    float solid=min(wing,ribbon);
    float light=min(rim,filament);
    float center=min(orb,min(cage,cage2));
    return center<min(solid,light)?float2(center,orb<center+.001?3.:4.):
           light<solid?float2(light,2.):float2(solid,wing<ribbon?.5:1.);
}
float3 turn(float3 p,float t){
    p.xy=rot(p.xy,-.30+.24*sin(t*.17));
    p.yz=rot(p.yz,.48+.15*sin(t*.28));
    p.xz=rot(p.xz,-t*.26);
    return p;
}
float3 sculpture(float2 uv,float t,float beat) {
    float s=t-52.5;
    float3 ro=float3(0.,.04,-4.88+.34*sin(s*.19));
    float3 p0=turn(ro,s);
    float3 dr=turn(ray(uv,ro,float3(0,.01,0),1.23),s);
    float rad=length(uv);
    float3 color=sky(uv+float2(-.45,.10),t,float3(.075,.035,.157));
    color+=float3(.119,.031,.18)*exp(-rad*2.7);
    for(int i=0;i<5;i++){
        float f=float(i);
        float2 p=rot(uv,.17+f*.23+.055*sin(s*.27))*float2(1.,1.4+f*.26);
        float a=atanp(p), r=length(p);
        float circle=glow(r-(.60+f*.125),.0014)*smoothstep(.15,.43,fract(a*.95+f*.43+s*.035));
        float marks=glow(r-(.69+f*.127),.012)*line(fract(a*(14.+f*12.))-.5,.015);
        color+=(circle*.44+marks*.093)*mix(float3(.29,.094,.52),float3(.08,.38,.53),f*.19);
    }
    float d=.4, id=0., mist=0., m2=0.;
    float3 p=p0;
    for(int i=0;i<110;i++){
        p=p0+d*dr;
        float2 res=sculptureMap(p,s);
        id=res.y;
        if(res.x<.002||d>8.3) break;
        mist+=max(.0,.032-res.x)*.29;
        m2+=max(.0,.064-length(float2(length(p.xz)-1.44,p.y)))*.07;
        d+=max(.002,res.x*.54);
    }
    if(d<8.3){
        float e=.004;
        float f=sculptureMap(p,s).x;
        float3 n=normalize(f-float3(sculptureMap(p-float3(e,0,0),s).x,
                                   sculptureMap(p-float3(0,e,0),s).x,
                                   sculptureMap(p-float3(0,0,e),s).x));
        float3 r=reflect(dr,n);
        float fresnel=pow(1.-max(0.,dot(n,-dr)),3.);
        float key=pow(max(0.,dot(r,normalize(float3(-.25,.78,-.31)))),5.);
        float fill=pow(max(0.,dot(r,normalize(float3(.8,-.4,.28)))),6.);
        float strip=glow(r.z+.5+r.y*.12,.063)*(.4+.6*smoothstep(-.7,.1,r.x));
        float strip2=glow(r.x+r.y*.16-.54,.082);
        float detail=fb(p.xz*32.+p.y*41.);
        color=float3(.034,.016,.06)*(.50+dot(n,n)*.14);
        color+=float3(.34,.79,1.1)*(key*.88+strip*.51)+float3(1.0,.18,.51)*(fill*.8+strip2*.33);
        color+=fresnel*float3(.11,.14,.4)+detail*.037+float3(.14,.08,.23)*mist;
        color*=id<.75?float3(.56,.82,1.):float3(1.1,.82,.82);
        if(id==2.) {
            float path=atanp(p.xz)/TAU;
            float chase=glow(fract(3.*path-s*.62)-.5,.10);
            color=mix(float3(.18,.043,.31),float3(1.9,.26,.62),chase)*(.79+.38*beat)+color*.57;
        }
        if(id==3.) {
            float lattice=glow(sin(29.*p.z+21.*p.x)*sin(39.*p.y),.085);
            color+=float3(.9,.2,.77)*lattice*(.77+.43*beat);
        }
        if(id==4.) color=float3(.12,.83,1.37);
    }
    return color+mist*float3(.22,.071,.38)+m2*float3(.5,.103,.38);
}

float2 cityMap(float3 p,float time) {
    float2 grid=float2(3.43,5.86);
    float2 ij=floor(p.xz/grid+.5);
    float2 q=p.xz-ij*grid;
    float h=1.5+sq(hash2(ij+8.))*8.6;
    float spread=1.-exp(-abs(ij.x)*.57);
    h*=.34+.85*spread;
    float angle=hash2(ij+2.)*.55-.275;
    q=rot(q,angle);
    float w=.37+hash2(ij)*.43;
    float taper=clamp(1.23-.44*p.y/h,.54,1.28);
    float d=box(float3(q.x,p.y-.72*h-.15,q.y),float3(w*taper,.28*h,w*.58*taper))-.026;
    float hat=box(float3(rot(q,.78),p.y-h-.24),float3(w*.42,w*.42,.16))-.016;
    float strut=length(q-float2(w*taper,0))-.024;
    strut=max(strut,abs(p.y-.73*h-.15)-.31*h);
    float edge=max(abs(p.y-.52*h)-.026,abs(max(abs(q.x),abs(q.y)*1.72)-w*taper)-.045);
    float spire=box(float3(q.x,p.y-.23*h,q.y),float3(w*.04,.24*h,.024));
    float solid=min(d,hat);
    float light=min(min(strut,edge),spire);
    if(ij.x==0. && hash2(ij+3.)<.85) return float2(.51,0.);
    return solid<light?float2(solid,.2):float2(light,1.);
}
float3 morning(float2 uv,float t,float beat) {
    float s=t-75.;
    float3 ro=float3(.64*sin(s*.27),1.31+.28*cos(s*.16),s*1.63);
    float3 dr=ray(uv,ro,ro+float3(.48+.42*sin(s*.17),.085,4.),1.45);
    float3 p0=ro;
    float water=0.;
    if(dr.y<0.) {
        water=-ro.y/dr.y;
        if(water<78.) {
            p0=ro+water*dr;
            p0.y=.04;
            float rip=noise(p0.xz*float2(.7,2.1)+float2(s*.25,s*.81))-.5;
            dr.y=-dr.y+.036*rip;
            dr.x+=rip*.028;
        } else water=0.;
    }
    float2 aur=uv;
    aur.y=dr.y;
    float3 c=sky(aur*1.44,t,float3(.025,.112,.157));
    float drift=.17*fb(float2(dr.x*3.,s*.061));
    float curtain=.18+.146*sin(3.*dr.x+.16*s)+drift;
    float rayNoise=fb(float2(dr.x*132.+s*.23,dr.x*10.));
    float ribbon=glow(aur.y-curtain,.039)*(.35+rayNoise*.95);
    ribbon+=exp(-max(0.,aur.y-curtain)*7.)*smoothstep(-.011,.036,aur.y-curtain)*pow(rayNoise,2.4)*.60;
    c+=ribbon*mix(float3(.012,.43,.46),float3(.34,.22,.59),smoothstep(.19,.42,aur.y))*.68;
    c+=glow(dr.y-.04,.088)*float3(.081,.32,.50);
    float moon=length(uv-float2(-.51,.39));
    if(water==0.) c+=glow(moon-.10,.008)*float3(.18,.45,.65)*.54;
    float dist=0., id=0., g=0.;
    float3 p=p0;
    for(int i=0;i<108;i++){
        p=p0+dist*dr;
        float2 res=cityMap(p,s);
        id=res.y;
        if(res.x<.006+dist*.0005||dist>64.)break;
        g+=glow(res.x,.15)*.0035;
        dist+=min(1.0,res.x*.82);
    }
    if(dist<64.){
        float e=.013, h=cityMap(p,s).x;
        float3 n=normalize(h-float3(cityMap(p-float3(e,0,0),s).x,
                                   cityMap(p-float3(0,e,0),s).x,
                                   cityMap(p-float3(0,0,e),s).x));
        float f=pow(1.-max(0.,dot(n,-dr)),2.);
        float sheen=max(0.,dot(reflect(dr,n),normalize(float3(-.3,.46,.58))));
        float bands=glow(fract(p.y*1.9)-.5,.043)*(.29+.71*noise(p.xz*6.));
        float3 glass=float3(.019,.084,.144)*(.80+1.4*sheen)+f*float3(.034,.22,.27);
        glass+=bands*float3(.08,.45,.55)*.28+pow(sheen,12.)*float3(.2,.48,.73);
        if(id>.8) glass=float3(.17,1.03,1.44)*(.58+.42*beat);
        c=mix(c,glass,exp(-dist*.043));
    }
    c+=g*float3(.14,.55,.72);
    if(water>0.) {
        float2 grids=fract(p0.xz*float2(.292,.343))-.5;
        float light=glow(grids.x,.019)*.043+glow(grids.y,.012)*.056;
        float ripple=glow(fract(p0.z*1.7+noise(p0.xz*.43)*.74+s*.31)-.5,.047);
        c=c*(.29+.48*exp(-water*.078))+float3(.009,.039,.068);
        c+=(light+ripple*.038)*float3(.16,.66,.89)*exp(-water*.07);
    }
    return c;
}

float3 firstLight(float2 uv,float t,float beat) {
    float s=t-93.75;
    float2 p=uv-float2(.105*sin(s*.21),.068+.059*sin(s*.31));
    p=rot(p,.22+.22*sin(s*.14));
    float R=.22+.168*smoothstep(0.,6.,s)-.13*smoothstep(14.,19.,s);
    float2 ob=p*float2(1.,1.45);
    float r=length(p), a=atanp(p), ra=length(ob), aa=atanp(ob);
    float3 c=sky(uv*1.03+float2(.6,s*.023),t,float3(.115,.033,.098));
    float3 ember=float3(1.16,.145,.041), gold=float3(1.12,.54,.145), blue=float3(.14,.51,1.11);
    float3 tint=mix(gold,blue,smoothstep(11.,16.8,s));
    float3 hot=mix(ember,float3(.37,.105,.95),smoothstep(12.,17.,s));
    float cor=fb(float2(cos(a),sin(a))*6.7+float2(s*.21,r*11.));
    float ray=pow(max(0.,cor),3.)*glow(r-R,.22);
    c+=tint*(ray*1.72+.091*glow(r-R,.46));
    float radial=fb(float2(aa*7.7,log(max(.018,ra))*10.3-s*1.8));
    float arms=.5+.5*cos(aa*6.-log(max(.019,ra))*6.4+s*1.15+radial*.90);
    float arms2=.5+.5*cos(aa*6.-log(max(.019,ra))*6.4+s*1.15+radial*.90+.65);
    float bands=pow(arms,9.)*exp(-abs(ra-(.37+.53*beat))*1.9)*smoothstep(R*.91,R*1.37,ra);
    c+=bands*mix(hot,tint,smoothstep(.22,.89,radial))*(.36+1.8*sq(radial))*(.71+.36*beat);
    c+=pow(arms2,22.)*smoothstep(R*1.09,R*1.6,ra)*exp(-ra*1.8)*tint*.29;
    float meshR=ra/(.056+s*.00088);
    float mesh=glow(fract(meshR+.30*noise(float2(aa*11.,r*8.)))-.5,.039);
    c+=mesh*pow(arms,2.)*smoothstep(R*.9,R*1.18,ra)*exp(-ra*1.75)*tint*.19;
    float3 corona=mix(tint,float3(1.09,.84,.59),cor*.8);
    c+=glow(r-R,.031+cor*.024)*corona*.70;
    c+=glow(r-R,.0045)*float3(1.25,1.02,.76);
    if(r<R) {
        float3 n=float3(p/R,sqrt(max(0.,1.-sq(r/R))));
        float d=dot(n,normalize(float3(-.89,.44,.33)));
        float2 uv2=float2(atan2(n.x,n.z)+s*.23,asin(n.y))*5.3;
        float f=fb(uv2+fb(uv2*4.8)*2.1);
        float gran=fb(uv2*5.2+f*10.);
        float loops=glow(f-.45,.045);
        float3 magma=mix(float3(.015,.006,.02),hot*.85,max(0.,d)*f);
        magma+=tint*gran*(.17+.59*loops)*(.65+.44*beat);
        c=magma+pow(1.-n.z,8.)*tint*.88;
    }
    for(int i=0;i<4;i++){
        float k=float(i);
        float vel=2.1+k*.59;
        float2 st=float2(aa*(19.8+k*14.),log(max(.015,ra))*vel-s*(.72+k*.17));
        float2 id=floor(st), f=fract(st)-.5;
        float h=hash2(id+23.+k*3.);
        f.x*=.8+1.5*h;
        c+=exp(-length(f*float2(11.,3.8))*3.2)*smoothstep(.62,1.,h)*
            smoothstep(R*.91,R*1.36,ra)*tint*.56;
    }
    float shock=fract(s*.533)*1.5;
    c+=glow(ra-R*.95-shock,.005+.009*shock)*tint*pow(1.-shock/1.5,2.)*.20;
    float streak=glow(p.y,.015)*exp(-abs(p.x)*2.7);
    c+=streak*tint*.21*(.73+.27*beat);

    // At the last downbeat the photosphere breaks into a travelling shock front.
    float burst=s-13.125;
    float gather=smoothstep(-2.2,-.08,burst)*(1.-smoothstep(.0,.48,burst));
    c+=gather*glow(r-R,.064)*float3(.65,.39,.30);
    if(burst>0.) {
        float collapse=smoothstep(.02,1.3,burst);
        float3 voidColor=sky(uv+float2(-burst*.018,.12),t,float3(.049,.019,.115));
        float expansion=.26+burst*.23;
        float3 plasma=mix(float3(1.13,.37,.09),float3(.27,.53,1.44),smoothstep(.3,2.4,burst));
        float spiral=pow(.5+.5*cos(a*8.+r*13.-burst*2.9+cor*1.6),7.);
        float petals=exp(-abs(r-expansion+r*.13*sin(a*8.-burst*1.2))/(.068+cor*.03));
        float fringe=glow(r-expansion+.049*cor,.008)*(.31+cor*1.13);
        voidColor+=(spiral*petals*.98+fringe*.45)*plasma;
        float spokes=fb(float2(cos(a),sin(a))*float2(12.,12.)+.38);
        float jet=pow(spokes,4.)*glow(r-expansion*.76,.23);
        voidColor+=jet*plasma*2.3+glow(r,.18)*plasma*.28;
        voidColor+=glow(r-(.034+.058*exp(-burst*.6)),.008)*float3(.37,.72,1.8);
        for(int i=0;i<5;i++){
            float k=float(i);
            float2 field=float2(a*(18.+k*8.6),r*(16.+k*4.)-burst*(3.7+k*1.41));
            float2 cell=floor(field), fractal=fract(field)-.5;
            float rand=hash2(cell+k*15.);
            fractal.x+=(rand-.5)*.75;
            float spark=glow(length(fractal*float2(1.35,.21/(1.+r*r))),.046);
            spark*=smoothstep(.67,1.,rand)*smoothstep(.08,.4,r)*glow(r-expansion*.57,.61);
            voidColor+=spark*mix(plasma,float3(.72,.91,1.27),rand*.5)*(.62+beat*.38);
        }
        float crosshair=glow(p.x*.28+p.y,.009)*glow(p.x,.43);
        voidColor+=crosshair*plasma*.28*exp(-burst*.29);
        c=mix(c,voidColor,collapse);
    }
    return c;
}

float typeInk(texture2d<float> tex,float2 p,float2 origin,float scale,int row) {
    float2 at=(p-origin)/scale;
    if(any(at < float2(0))||at.x>=1024.||at.y>=80.) return 0.;
    constexpr sampler samp(coord::normalized, address::clamp_to_edge,filter::linear);
    return tex.sample(samp,(float2(at.x,at.y+float(row)*80.)+.5)/float2(1024,1024)).a;
}
fragment float4 film(float4 pos [[position]],constant Uniform &u [[buffer(0)]],
                     texture2d<float> titles [[texture(0)]]) {
    float2 uv=(pos.xy-.5*u.size)/u.size.y;
    uv.y=-uv.y;
    float t=u.t;
    float quarter=t*(128./60.);
    float beat=exp(-fract(quarter)*5.5);
    float eighth=exp(-fract(quarter*2.)*11.);
    int scene=0;
    float start=0., last=15.;
    float3 c;
    if(t<15.) c=eclipse(uv,t,beat);
    else if(t<33.75) {scene=1;start=15.;last=33.75;c=engine(uv,t,beat);}
    else if(t<52.5) {scene=2;start=33.75;last=52.5;c=basin(uv,t,beat);}
    else if(t<75.) {scene=3;start=52.5;last=75.;c=sculpture(uv,t,beat);}
    else if(t<93.75) {scene=4;start=75.;last=93.75;c=morning(uv,t,beat);}
    else if(t<112.5) {scene=5;start=93.75;last=112.5;c=firstLight(uv,t,beat);}
    else {
        scene=6;start=112.5;last=120.;
        c=sky(uv,t,float3(.016,.039,.095))*.63;
        float2 p=uv-float2(0,.181);
        float r=length(p);
        float a=atanp(p);
        c+=glow(r-(.088+.021*sin((t-start)*.46)),.002)*
            (.34+.66*sq(sin(a+.42)))*float3(.19,.52,.78)*.61;
        c+=glow(r,.105)*float3(.065,.19,.33);
    }
    float local=t-start;
    float shutter=smoothstep(.0,scene==0?2.3:.71,local)*smoothstep(.0,scene==6?1.8:.62,last-t);
    float2 plate=pos.xy/u.size;
    float edge=(1.-smoothstep(.42,.88,max(abs(uv.y)*1.04,abs(uv.x)*.69)));
    c*=shutter*edge*(.92+.085*beat+.024*eighth);
    c=max(c,0.);
    c=c*(2.15*c+.12)/(c*(2.16*c+.57)+.14);
    c=pow(clamp(c,0.,1.),float3(.485));
    c*=1.-.16*dot(uv,uv);
    c+=(hash2(pos.xy+floor(t*30.)*.112)-.5)*.043;
    float2 coords=pos.xy*(720./u.size.y);
    float width=720.*u.size.x/u.size.y;
    float ink=0.;
    if(scene==0 || scene==6) {
        float gate=scene==0?smoothstep(2.6,4.4,t)*smoothstep(0.,2.15,13.-t):
            smoothstep(.3,1.5,local)*smoothstep(.02,1.45,120.-t);
        float sc=min(width/975.,1.);
        float centerY=scene==0?557.:357.;
        ink=gate*typeInk(titles,coords,float2((width-1024.*sc)*.5,centerY),sc,0);
        ink+=gate*.66*typeInk(titles,coords,float2((width-1024.*sc)*.5,centerY+72.*sc),sc,scene==0?1:7);
        float2 lk=float2(coords.x-width*.5,coords.y-centerY+14.);
        ink+=gate*.59*step(abs(lk.x),35.)*step(abs(lk.y),.5);
    } else {
        float stay=smoothstep(.44,1.35,local)*smoothstep(.0,2.,7.3-local);
        ink+=stay*.78*typeInk(titles,coords,float2(43.,608.),1.,1+scene);
        ink+=stay*.65*step(abs(coords.y-638.),.49)*step(abs(coords.x-32.),7.);
    }
    float corner=min(plate.x,1.-plate.x);
    float yedge=min(plate.y,1.-plate.y);
    float frame=max(step(abs(corner-.018),.00055)*step(abs(yedge-.052),.012),
                    step(abs(yedge-.041),.0007)*step(abs(corner-.025),.007));
    ink+=frame*.27*shutter;
    c=mix(c,float3(.84,.92,.975),clamp(ink,0.,1.));
    return float4(clamp(c,0.,1.),1);
}
