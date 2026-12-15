#include <metal_stdlib>
using namespace metal;
#define F float2
#define C float3
#define S smoothstep
#define PI 3.14159265
#define TAU 6.28318531
#define ice C(.062,.54,1.)
#define fire C(1.,.212,.032)
#define gold C(1.,.53,.174)
#define ruby C(1.,.022,.069)
#define plum C(.48,.072,1.)
F R(F v,float a){float c=cos(a),s=sin(a);return F(c*v.x-s*v.y,s*v.x+c*v.y);}
float sq(float f){return f*f;}
float hash(F p){
    C a=fract(p.xyx*C(.1031,.103,.0973));
    a+=dot(a,a.yzx+33.33);return fract((a.x+a.y)*a.z);
}
float noise(F p){
    F i=floor(p),u=fract(p);
    u=u*u*(3.-2.*u);
    return mix(mix(hash(i),hash(i+F(1,0)),u.x),mix(hash(i+F(0,1)),hash(i+1.),u.x),u.y);
}
float fb(F p){
    float a=0,v=.52;
    for(int i=0;i<5;i++){a+=v*noise(p);p=R(p,1.14)*2.12+9.2;v*=.49;}
    return a;
}
float line(float d,float w){return w/(abs(d)+w);}
float bell(float d,float w){return exp(-abs(d)/w);}
float dust(F p,float scale,float seed){
    F v=p*scale+seed;
    F id=floor(v);F f=fract(v)-.5;
    float h=hash(id);
    f+=(fract(F(h,h*35.2))-.5)*.8;
    return exp(-dot(f,f)*100.)*pow(hash(id+239.),13.)*(.54+.46*sin(seed+h*250.));
}
C stars(F p,float t){
    F v=R(p,.38);
    float a=fb(v*2.+F(-.07*t,1));
    float b=fb(v*F(3,5)+a*2.+.03*t);
    float streak=bell(v.y+.6*(a-.5),.18);
    C c=(.02+.32*streak)*mix(ice,fire,S(.31,.77,a))*pow(b*1.65,4.);
    c+=C(.72,.86,1.)*(dust(p,98.,1.)+dust(p,53.,6.)*1.9+dust(p,26.,3.)*.86);
    return c;
}
C corona(F v,float size,float time,float intensity){
    float r=length(v),a=atan2(v.y,v.x);
    float d=r-size;
    F dir=v/max(.0001,r);
    float f=fb(dir*8.+r*2.+time*.27);
    float flare=fb(dir*42.+time*.21-r*5.);
    float wisps=fb(R(v,time*.04)*16.+2.*f+2.*flare);
    float ray=pow(max(0.,f*1.7),3.)*(.35+flare*flare*4.);
    C c=fire*bell(d,.196)*ray*.69;
    c+=mix(ruby,gold,wisps)*bell(d,.031+.037*wisps)*(1.+ray*1.2);
    c+=C(1,.74,.34)*bell(d,.005)*7.;
    c+=C(1.,.93,.75)*bell(d,.00165)*9.;
    float gem=length(v-R(F(size,0),time*.18+.2));
    c+=gold*.038/(.001+gem)+fire*bell(v.y-size*sin(time*.18+.2),.0025)*bell(gem,.38)*2.;
    c*=intensity;
    return mix(C(.001,.001,.004)+.15*ruby*bell(d,.009),c,S(-.001,.001,d));
}
float terrain(F p){
    float edge=S(.35,2.4,abs(p.x));
    float h=noise(p*.54)+noise(R(p,1.2)*1.47)*.37+noise(p*4.)*.111+noise(p*11.)*.037;
    return edge*(.34+h*h*1.72)-.22;
}
C dawn(F uv,float b,bool ending){
    float t=b*.32;
    F sun=F(0,ending?.32-b*.014:-.12+.365*S(0.,24.,b));
    float size=ending?.31-.003*b:.19+.0034*b;
    F v=uv-sun;
    C c=stars(uv+F(t*.004,0),t)*.62+ice*.034;
    c*=S(size-.002,size+.001,length(v));
    c+=corona(v,size,t,1.);
    float horizon=-.111+.018*sin(.35*t);
    float y=uv.y-horizon;
    c+=fire*bell(y,.12)*(.28+1.4*bell(uv.x,.34))*S(size-.01,size+.01,length(v));
    if(ending){
        if(y<0.){
            float d=1./max(.003,-y);
            F p=F(uv.x*d,d+t*.73);
            float n=fb(p*F(1.7,5.));
            F w=F(uv.x,-y+horizon)-sun+F(.1,.26)*(n-.5);
            float ring=abs(length(w)-size);
            c=(ice*.07+fire*.17)*(.32+n*n)+fire*bell(uv.x,.31)*(.41+2.*n*n);
            c+=gold*(bell(ring,.041)*3.+bell(uv.x,.16)*1.37)*S(.29,.83,n);
            c*=.43+.58*exp(4.*y);
        }
    }else{
        C ro=C(.13*sin(t*.4),.84+.33*cos(t*.44),t*1.3);
        C rd=normalize(C(uv.x,y,1.24));
        float z=.05; F p;
        for(int i=0;i<74;i++){
            p=ro.xz+rd.xz*z;
            float h=ro.y+rd.y*z-terrain(p);
            if(h<.003*z||z>32.)break;
            z+=max(.014,.54*h);
        }
        if(z<32.){
            F e=F(.011,0);
            C n=normalize(C(terrain(p-e)-terrain(p+e),.022,terrain(p-e.yx)-terrain(p+e.yx)));
            C l=normalize(C(-uv.x,sun.y+.27,1));
            float rim=pow(saturate(1.+dot(n,rd)),3.);
            float refl=pow(saturate(dot(reflect(rd,n),l)),12.);
            c=(ice*.018+fire*.027)*(.3+n.y)+fire*(rim*.17+refl*2.7)*bell(uv.x,.57);
            c+=mix(C(.038,.065,.114),fire*.91,bell(uv.x,.45))*(1.-exp(-.105*z));
            if(p.x*p.x<.42)c+=fire*bell(p.x,.17)*(.34+3.*refl);
        }
    }
    for(int i=0;i<3;i++){
        F p=uv+F(.004,-.025)*t*float(i+1);
        c+=gold*dust(p,23.+i*12.,i+1.)*1.8;
    }
    return c;
}
// An armillary sphere cut from concentric sheets of etched metal.
C orrery(F uv,float b){
    float t=b*.234;
    float zoom=.89+.016*b+2.9*pow(b/32.,8.);
    F v=R(uv,.14*t)/zoom;
    C ro=C(.22*sin(t),.1*cos(t),-2.32);
    C rd=normalize(C(v,1.46));
    F center=v+ro.xy*.63;
    C c=stars(v+F(.014*t,0),t)*1.75;
    float r=length(center);
    float depth=100.;
    if(r<.129){
        C n=C(center/.129,-sqrt(saturate(1.-sq(r/.129))));
        float gas=fb(n.xy*4.+fb(n.xy*7.+t*.33)+t);
        c=ice*(.5+gas*gas*10.)+C(.5,.91,1.)*pow(1.+n.z,4.)*12.;
        depth=length(ro)-.2*abs(n.z);
    }
    for(int i=0;i<12;i++){
        float k=i;
        float radius=.315+.119*k;
        float a=t*(.35+.023*k)+k*2.4;
        float tilt=.44+1.05*sin(.72*t+k*1.73);
        C n=C(R(F(sin(tilt),0),a),cos(tilt));
        float z=-dot(ro,n)/dot(rd,n);
        if(z<.01||z>depth)continue;
        C p=ro+z*rd;
        float off=length(p)-radius;
        if(abs(off)>.065)continue;
        F u=R(p.xy,-a);
        float angle=fract(atan2(u.y,u.x*cos(tilt)-p.z*sin(tilt))/TAU+.5+.07*t*(i%2?1.:-1.));
        float rep=16.+4.*k;
        float cell=floor(angle*rep);
        float f=fract(angle*rep);
        float m=hash(F(cell,k));
        float tick=fract(angle*rep*6.);
        float w=.021+.032*m;
        if(abs(off)>w||f<.038)continue;
        depth=z;
        float spec=pow(abs(cos(angle*TAU-a-t)),14.);
        float seam=bell(abs(off)-w,.004)+bell(off+w*.55,.0017);
        float notch=step(.73,tick)*step(.18,off/w);
        C metal=mix(C(.032,.026,.032),gold,.12+.4*m)*(.22+spec*2.);
        c=metal*(1.-.91*notch)+gold*seam*(.48+spec*4.);
        c+=ice*bell(off,.0028)*(.44+3.*step(.46,m));
        c+=gold*bell(f-.15,.032)*2.5;
        c+=ice*.05/radius;
    }
    c+=ice*.087/(.017+r*r*5.)+ice*bell(center.y,.002)*bell(center.x,.57)*1.75;
    c+=gold*dust(v+F(0,-t*.032),29.,2.)*3.;
    return c;
}
// Rays through a stack of moving, faceted apertures.
C transit(F uv,float b){
    float t=b*.32;
    F p=R(uv,.45*sin(t*.94)+t*.29);
    p+=F(.134*sin(t*1.42),.125*cos(t*1.19));
    float r=length(p);
    float travel=b*1.72+.057*sin(TAU*b);
    C c=C(0.);
    for(int i=0;i<25;i++){
        float z=float(i)+1.-fract(travel);
        float k=floor(travel)+i;
        F q=p*(z*.39)+F(.39*sin(k*.34),.35*cos(k*.29));
        q=R(q,k*.098+t*.41);
        float a=atan2(q.y,q.x)/TAU+.5;
        float l=length(q)*cos((fract(a*6.)-.5)*TAU/6.);
        float radius=.74+.135*sin(k*.7+t);
        float d=l-radius;
        float h=hash(F(k,floor(a*48.)));
        C hue=mix(ice,fire,step(.65,hash(F(k,1.))));
        float fog=exp(-.117*z)*S(0.,.78,z);
        float sector=fract(a*6.);
        float stripe=step(.64,fract(a*72.));
        float energy=bell(d,.016)*(.38+4.*step(.36,h))+bell(d+.079,.006)*2.*stripe;
        c+=hue*fog*(energy+bell(d,.097)*.16);
        c+=C(.65,.91,1.)*fog*bell(d,.004)*4.;
        if(d>0.){
            float g=fract(a*48.);
            c+=hue*fog*(.034+.31*h*h+.7*bell(g,.061))*(.36+stripe);
            c+=fog*hue*bell(sector-.5,.005)*5.;
            break;
        }
    }
    c+=ice*.01/(.01+r*r)+C(.32,.68,1.)*bell(r,.042)*3.;
    float a=atan2(p.y,p.x)*37.;
    c+=ice*step(.96,hash(F(floor(a),1.)))*bell(fract(a)-.5,.04)*r*1.72;
    return c;
}
float sponge(C p){
    p=abs(fract(p*.5+.5)*2.-1.);
    float d=-1.,s=1.;
    for(int i=0;i<5;i++){
        float crossbar=min(max(p.x,p.y),max(min(p.x,p.y),p.z));
        d=max(d,(.333333-crossbar)*s);
        p=abs(fract(p*1.5+.5)*2.-1.);
        s*=.3333333;
    }
    return d;
}
C temple(F uv,float b){
    float t=.25*b;
    C ro=C(.152*sin(t*1.3),.15*cos(t*1.6),t*1.88);
    C rd=normalize(C(uv,.72+.12*cos(t)));
    rd.xy=R(rd.xy,.38*t+.31*sin(t*2.));
    rd.xz=R(rd.xz,.41*sin(t*1.3));
    rd.yz=R(rd.yz,.32*cos(t*1.6));
    float z=.001;
    int j=0;
    for(;j<76;j++){
        float d=sponge(ro+z*rd);
        if(d<.00076*z+.00012||z>9.)break;
        z+=d;
    }
    C p=ro+z*rd;
    C c=0.;
    float pulse=exp(-5.*fract(b));
    C tint=mix(gold,ice,S(14.,18.,b));
    C mist=mix(C(.033,.073,.15),C(.147,.033,.06),S(14.,18.,b));
    if(z<9.){
        float eps=.00026+.00064*z;
        C e=C(eps,0,0);
        C n=normalize(C(sponge(p+e.xyy)-sponge(p-e.xyy),sponge(p+e.yxy)-sponge(p-e.yxy),sponge(p+e.yyx)-sponge(p-e.yyx))+C(.000001));
        float occ=.25+.75*saturate(sponge(p+n*.061)*16.);
        occ*=.42+.58*saturate(sponge(p+n*.015)*65.);
        C l=C(.18*sin(t*3.),.16,ro.z+.94)-p;
        float lum=1./(.29+dot(l,l));
        float diff=saturate(dot(n,normalize(l)));
        float spec=pow(saturate(dot(reflect(rd,n),normalize(l))),9.);
        C pattern=abs(fract(p*13.5+.5)-.5);
        float filaments=max(pattern.x,max(pattern.y,pattern.z));
        float circuit=bell(filaments-.454,.016);
        float waveLight=bell(fract((p.z-t*2.6)*.5)-.5,.094);
        c=(tint*(.16+1.6*diff+1.8*spec)*lum+C(.083,.12,.17))*occ;
        c*=.53+.47*noise(p.xy*48.+p.z*32.);
        c+=tint*circuit*(.13+waveLight*2.7+.3*pulse);
        c+=tint*(.3+pulse)*waveLight*pow(1.-abs(dot(n,rd)),3.);
        c*=1.-.75*S(24.,76.,float(j));
    }
    c=mix(c,mist*2.,1.-exp(-.51*z));
    c+=tint*bell(length(rd.xy),.085)*1.57;
    return c;
}
// A many-layered glass anemone.
C bloom(F uv,float b){
    float t=b*.21;
    F p=R(uv,.19*t);
    p.x*=.84+.19*sin(t*.71);
    float r=length(p);
    float a=atan2(p.y,p.x);
    C c=stars(uv+F(0,t*.007),t)*.62+plum*.043;
    float petals=5.;
    for(int i=0;i<44;i++){
        float k=i/44.;
        float q=a+t*.32+k*2.6+.47*sin(3.*r-t+k*2.5);
        float u=q*petals+.72*S(13.,19.,b)*sin(q*2.+t);
        float shape=.36+.12*cos(u)+.031*sin(2.*u+t)+.021*sin(3.*q+t);
        shape*=.33+1.18*k;
        shape+=.047*sin(k*9.-t*1.4+3.*q)+.034*sin(t*1.75);
        float d=r-shape;
        float h=.5+.5*sin(u+2.*k+t);
        C pigment=mix(mix(ice,plum,.52),mix(ruby,C(1,.32,.49),k),h);
        float bead=pow(saturate(.5+.5*cos(q*97.+k*133.+t*3.)),14.);
        float f=pow(.51+.49*sin(37.*k+2.*u-3.*t),4.);
        c+=pigment*(.052+f*.42)*(bell(d,.00145)*2.8+bell(d,.014)*.19);
        c+=C(1.,.51,.3)*bead*bell(d,.0026)*1.32*f;
    }
    c+=mix(plum,fire,.5+.5*sin(a*5.+t))*bell(r,.104)*1.4;
    c+=C(1.,.5,.34)*bell(r,.029)*4.;
    c+=C(1,.5,.5)*dust(uv+F(.12,-.05)*t,36.,8.)*2.;
    return c;
}
C city(F uv,float b){
    float t=b*.29;
    float roll=.19*sin(t*1.51)+PI*S(11.,17.,b)+PI*S(24.,31.,b);
    F q=R(uv,roll);
    C rd=normalize(C(q,.89));
    rd.xz=R(rd.xz,.17*sin(.9*t));
    rd.yz=R(rd.yz,.085*cos(1.48*t));
    C ro=C(.48+.62*sin(1.47*t),1.43+.58*sin(.74*t),3.7*t);
    F v=rd.xy/max(rd.z,.1)-F(0,.085);
    float r=length(v);
    C c=stars(rd.xy,t)*.38+plum*.052;
    c+=ruby*.092/(.067+r*r*4.);
    c+=mix(fire,ruby,S(-.17,.16,-v.y))*3.*(1.-S(.197,.2,r))*S(.0,.04+max(0.,-v.y)*2.,fract(v.y*48.-t*.52));
    F id=floor(ro.xz),sg=sign(rd.xz);
    F inv=1./max(abs(rd.xz),F(.00001));
    F next=(.5+sg*(id+.5-ro.xz))*inv;
    float z=0.;
    for(int i=0;i<51;i++){
        float h=hash(id);
        float side=abs(id.x);
        float height=.36+(1.1+h*h*7.)*S(.51,4.,side);
        float width=.23+.22*hash(id+7.);
        C center=C(id.x+.5,height*.5,id.y+.5);
        C box=C(width,height*.5,width);
        C m=1./(rd+.000001);
        C base=(center-ro)*m;
        C dist=box*abs(m);
        C a=base-dist,o=base+dist;
        float nearz=max(a.x,max(a.y,a.z));
        float farz=min(o.x,min(o.y,o.z));
        if(nearz<farz&&nearz>0.&&nearz<42.){
            z=nearz;
            C p=ro+z*rd-center;
            F u=F(a.x>a.z?p.z:p.x,p.y);
            bool roof=a.y==nearz;
            if(roof)u=p.xz;
            F window=u*F(12.,18.);
            float lit=hash(floor(window)+id*124.);
            F f=abs(fract(window)-.5);
            C hue=mix(ice,ruby,step(.49,h));
            if(h>.87)hue=gold;
            float edge=min(width-abs(u.x),(roof?width:box.y)-abs(u.y));
            float glow=bell(edge,.006+.00054*z);
            float light=step(.51,lit)*step(f.x,.33)*step(f.y,.25)*pow(lit,6.);
            c=hue*(light*(roof?.13:1.04)+glow*(.21+1.6*h));
            c+=hue*bell(u.y-box.y+.083,.014)*2.;
            c+=C(.024,.014,.049)*(.5+u.y/height);
            c+=ruby*.009*z;
            c=mix(c,ruby*.49,1.-exp(-.019*z));
            break;
        }
        if(next.x<next.y){id.x+=sg.x;next.x+=inv.x;}else{id.y+=sg.y;next.y+=inv.y;}
    }
    float ground=-ro.y/rd.y;
    if(ground>0.&&(z==0.||ground<z)){
        F p=ro.xz+rd.xz*ground;
        float d=abs(p.x-.5);
        float road=bell(d-1.024,.012)+bell(d-.79,.017)+bell(fract(p.y*.51)-.5,.021)*.39;
        c=mix(ice,ruby,S(.1,1.3,d))*(road*1.9+.08);
        c+=ruby*bell(d,.38)*(.35+noise(p*F(27,4)));
    }
    c+=ruby*bell(r,.3)*.25;
    return c;
}
// Recursive crystal. Sort, twist and fold the same chamber at seven scales.
float crystalDE(C p,F twist,thread float &trap){
    float scale=1.;
    trap=9.;
    for(int j=0;j<7;j++){
        p=abs(p);
        if(p.x<p.y)p.xy=p.yx;
        if(p.x<p.z)p.xz=p.zx;
        if(p.y<p.z)p.yz=p.zy;
        p=p*2.18-C(1.09,.52,.21);
        p.yz=F(dot(p.yz,twist),dot(p.yz,F(-twist.y,twist.x)));
        scale*=2.18;
        if(j>0)trap=min(trap,abs(p.z)+.37*abs(p.x));
    }
    return (length(p)-.92)/scale;
}
C crystal(F uv,float b){
    float t=.184*b;
    float kick=exp(-5.*fract(b));
    float orbit=.16+.3*sin(t*.71);
    float tilt=.44+.28*cos(t*1.35);
    F twist=R(F(1,0),.43+.46*sin(t*.85)+.038*kick);
    float dist=3.32-.98*pow(sin(.43*t),4.)-.72*S(26.,32.,b);
    C ro=C(0,0,-dist);
    C rd=normalize(C(uv,1.21+.08*sin(.66*t)));
    ro.yz=R(ro.yz,tilt);rd.yz=R(rd.yz,tilt);
    ro.xz=R(ro.xz,t+orbit);rd.xz=R(rd.xz,t+orbit);
    float z=max(.01,dist-1.42),trap=0.,glow=0.;
    float eps=.001;
    int j=0;
    for(;j<76;j++){
        eps=.00042*z;
        float d=crystalDE(ro+z*rd,twist,trap);
        if(d<eps||z>dist+1.5)break;
        glow+=.026*exp(-abs(d)*21.);
        z+=d*.91;
    }
    C col=mix(ice,C(.062,1.,.51),.5+.5*sin(t));
    C c;
    if(z<dist+1.5&&j<76){
        C p=ro+z*rd;
        F e=F(eps,-eps);
        float h;
        C n=normalize(e.xyy*crystalDE(p+e.xyy,twist,h)+
                      e.yyx*crystalDE(p+e.yyx,twist,h)+
                      e.yxy*crystalDE(p+e.yxy,twist,h)+
                      e.xxx*crystalDE(p+e.xxx,twist,h)+.000001);
        float ao=.26+.74*saturate(crystalDE(p+n*.086,twist,h)*11.6);
        float rim=pow(1.-saturate(dot(-rd,n)),3.);
        C ray=reflect(rd,n);
        C light=normalize(C(-.74,.87,-.33));
        float hot=pow(saturate(dot(ray,light)),12.);
        float cold=pow(saturate(dot(ray,-light)),7.);
        float rings=bell(fract(length(p)*3.1-t*.98)-.51,.059);
        float vein=bell(trap-.036,.009);
        c=(.094*col+.28*gold*saturate(dot(n,light))+hot*gold*3.4+cold*col*2.3)*ao;
        c+=col*(rim*.84+.5*vein+(.14+3.*vein)*rings)*(1.+kick*.6);
        c+=gold*pow(1.-ao,3.)*rings*3.;
    }else{
        F p=R(uv,.22*t);
        c=stars(p,t)*.68;
        c+=gold*bell(length(p)-.424,.006)*.65+col*bell(length(p)-.43,.17)*.34;
        c+=col*bell(uv.y,.0034)*.68;
    }
    c+=col*glow*glow*.52;
    c+=gold*dust(uv+F(.015,-.03)*t,21.,7.)*1.25;
    return c;
}
float seg(F p,F a,F b){
    F v=b-a;
    return length(p-a-v*saturate(dot(p-a,v)/dot(v,v)));
}
float typeface(F uv,float scale){
    F p=uv/scale;
    float i=clamp(floor(p.x/1.49+3.),0.,5.);
    p.x-=(i-2.5)*1.49;
    F a=F(-.38,.52),b=F(.38,.52),d=-a,e=-b;
    if(i==1.||i==3.||i==5.)return min(seg(F(abs(p.x),p.y),b,F(0,0)),seg(p,F(0,0),F(0,-.52)));
    if(i==2.)return min(min(seg(p,a,b),seg(p,d,e)),seg(p,e,b));
    if(i==4.){
        float arc=abs(length(p)-.524);
        return min(p.x>0.&&p.y>0.?min(length(p-F(0,.524)),length(p-F(.524,0))):arc,seg(p,F(.024,0),F(.524,0)));
    }
    p=p.y<0.?-p:p;
    return min(min(seg(p,b,F(-.189,.52)),seg(p,F(-.189,0),F(.189,0))),
        p.x<-.189?abs(length(p-F(-.189,.26))-.26):1.);
}
kernel void scene(texture2d<half,access::write> o,constant float &beat[[buffer(0)]],uint2 id[[thread_position_in_grid]]){
    F uv=(F(id)+.5)/F(o.get_width(),o.get_height())-.5;
    uv*=F(2,-1);
    int part=int(beat/32.);
    float b=beat-32.*part;
    float hit=exp(-6.*fract(beat));
    if(part==6&&b>=16.&&b<24.){
        int seq[]={2,3,1,5,2,4,3,1};
        int cut=int(b-16.);
        part=seq[min(7,cut)];
        uv=R(uv,PI*.125*cut);
        b=fract(b)*1.5+cut*3.;
    }
    if(part==2||part==3||part==5)uv*=1.-.034*hit;
    C c;
    switch(part){
    case 1:c=orrery(uv,b);break;
    case 2:c=transit(uv,b);break;
    case 3:c=temple(uv,b);break;
    case 4:c=bloom(uv,b);break;
    case 6:c=crystal(uv,b);break;
    case 5:c=city(uv,b);break;
    default:c=dawn(uv,b,part==7);break;
    }
    c*=1.+.085*hit;
    if(part==0||part==7){
        float fade=part==0?S(7.,11.,b)*(1.-S(24.,29.,b)):S(14.,21.,b);
        float y=part==0?-.217:.018;
        float d=typeface(uv-F(0,y),.085+.00061*b);
        if(part==7)c*=1.-S(13.,28.,b);
        float letter=(1.-S(.011,.033,d))*2.2+bell(d,.094)*.094;
        float veil=exp(-sq((uv.y-y)*10.)-sq(uv.x*2.));
        c*=1.-.86*fade*veil;
        c+=C(1,.89,.73)*letter*fade*(1.+bell(uv.x+.52-.083*(b-(part==7?16.:7.)),.043)*1.68);
    }
    float edge=fract(beat/32.)*32.;
    float flash=exp(-edge*3.2)+.6*pow(edge/32.,62.);
    if(beat>=192.&&beat<224.)flash+=.12*exp(-fract(beat*.25)*18.);
    c+=C(1.,.72,.52)*flash*.55;
    c*=S(0.,5.,beat)*(1.-S(250.,255.8,beat));
    o.write(half4(half3(clamp(c,0.,20.)),1),id);
}
constexpr sampler sm(coord::normalized, address::clamp_to_edge,filter::linear);
kernel void reduceHDR(texture2d<half,access::write> o,texture2d<half> src,uint2 id[[thread_position_in_grid]]){
    F dx=1./F(o.get_width(),o.get_height());
    F p=(F(id)+.5)*dx;
    F v=dx*.43;
    half4 c=src.sample(sm,p)*.5h;
    c+=(src.sample(sm,p+v)+src.sample(sm,p-v)+src.sample(sm,p+F(v.x,-v.y))+src.sample(sm,p+F(-v.x,v.y)))*.125h;
    o.write(c,id);
}
C aces(C c){return saturate((c*(2.51*c+.03))/(c*(2.43*c+.59)+.14));}
kernel void finish(texture2d<half,access::write> o,array<texture2d<half>,7> tx[[texture(1)]],constant float &b[[buffer(0)]],uint2 id[[thread_position_in_grid]]){
    F dim=F(o.get_width(),o.get_height());
    F xy=(F(id)+.5-dim*.5)/min(dim.x,dim.y*2.);
    F uv=xy*F(1,2)+.5;
    if(any(uv<0.)||any(uv>1.)){o.write(half4(0,0,0,1),id);return;}
    float r=dot(xy,xy);
    F shift=xy*(.00085+.004*r);
    C c=C(tx[0].sample(sm,uv+shift).r,tx[0].sample(sm,uv).g,tx[0].sample(sm,uv-shift).b);
    C blur=0;
    for(int i=1;i<=6;i++)blur+=C(tx[i].sample(sm,uv).rgb)*(.048+i*.011);
    c=(c+blur*.72)*(.81-1.42*r);
    c=pow(aces(c*.86),C(.4545));
    float grain=hash(F(id)+fract(b*6.32)*163.)-.5;
    c+=grain*.031*S(.0,.15,c.g);
    o.write(half4(half3(c),1.),id);
}
