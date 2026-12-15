#include <metal_stdlib>
using namespace metal;

struct Frame { float4 time; float4 screen; };
struct Vertex { float4 position [[position]]; float2 uv; };
vertex Vertex triangle(uint i [[vertex_id]]) {
    float2 p=float2((i<<1)&2,i&2);
    return {float4(p*float2(2,-2)+float2(-1,1),0,1),p};
}

constant float pi=3.14159265;
float sat(float x) { return clamp(x,0.,1.); }
float hash(float n) { return fract(sin(n*27.619+12.48)*43758.5453); }
float hash2(float2 p) { return hash(dot(p,float2(17.31,97.93))); }
float noise(float2 p) {
    float2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);
    return mix(mix(hash2(i),hash2(i+float2(1,0)),f.x),
               mix(hash2(i+float2(0,1)),hash2(i+1.),f.x),f.y);
}
float2 rot(float2 p,float a) {
    float c=cos(a),s=sin(a); return float2(c*p.x-s*p.y,s*p.x+c*p.y);
}
float box(float3 p,float3 b) {
    float3 q=abs(p)-b;
    return length(max(q,0.))+min(max(q.x,max(q.y,q.z)),0.);
}
float capsule(float3 p,float3 a,float3 b,float r) {
    float3 q=p-a,d=b-a; return length(q-d*sat(dot(q,d)/dot(d,d)))-r;
}
float ell(float3 p,float3 r) { return (length(p/r)-1.)*min(r.x,min(r.y,r.z)); }
float2 uni(float2 a,float d,float id) { return d<a.x ? float2(d,id) : a; }
float roof(float3 p,float width,float depth) {
    return max(abs(p.z)-depth,max(-p.y-.055,
           max(abs(p.x)-width-.06,(p.y+(abs(p.x)-width)*.63)*.84)));
}
float bounce(float beat) { return exp2(-9.*fract(beat)); }
struct House { float3 q; float base; float h; float w; float d; float seed; };
House riverHouse(float3 p) {
    float side=p.x<0.?-1.:1., start=side<0.?8.75:6.8;
    float row=max(0.,floor((abs(p.x)-start)/2.8));
    float zz=p.z+row*.88+side*.37;
    float lane=floor(zz/1.82),seed=hash(row*113.+lane*19.+side*53.);
    float base=.39+row*.77;
    float3 q=float3(abs(p.x)-(start+row*2.8+1.4)+(seed-.5)*.23,p.y-base,
                     fract(zz/1.82)*1.82-.91);
    return {q,base,2.25+seed*1.95,1.11,.79+seed*.06,seed};
}
House alleyHouse(float3 p) {
    float side=p.x<0.?-1.:1., z=(p.z+side*.72)/2.4;
    float seed=hash(floor(z)*29.+side*5.);
    float3 q=float3(abs(p.x)-3.08+(seed-.5)*.39,p.y,fract(z)*2.4-1.2);
    return {q,0.,3.7+2.25*seed,1.14,1.17,seed};
}
float2 home(House h,float2 r) {
    r=uni(r,box(h.q-float3(0,h.h*.5,0),float3(h.w,h.h*.5,h.d)),4.);
    r=uni(r,roof(h.q-float3(0,h.h,0),h.w,h.d+.045),5.);
    return r;
}
float2 span(float3 p,float2 r) {
    float x=abs(p.x),z=abs(p.z);
    float bound=box(p-float3(0,3.06,0),float3(11.25,3.18,1.14));
    if(bound>.19) return uni(r,bound,0.);
    float d=box(p-float3(0,5.72,0),float3(11.2,.115,.89));
    d=min(d,box(p-float3(0,1.36,0),float3(10.65,.085,.65)));
    float a=length(float2(p.x,p.y*2.06-.41));
    float rp=abs(a-10.32)*.46, rz=abs(z-.75);
    float arch=max(max(rp-.055,rz-.071),.20-p.y);
    float lower=max(max(abs(a-9.83)*.46-.042,rz-.066),.18-p.y);
    float panel=abs(fract(p.x/.69+.5)-.5)*.69;
    float scissor=abs(fract((p.x+p.y*.92)/.72+.5)-.5)*.50;
    scissor=min(scissor,abs(fract((p.x-p.y*.92)/.72+.5)-.5)*.50);
    float cage=max(max(a-10.37,9.78-a)*.46,max(rz-.043,p.y<.24?.24-p.y:scissor-.026));
    float strut=max(max(panel-.024,rz-.047),max((10.28-a)*.46,p.y-5.73));
    float railTop=max(max(abs(p.y-6.02)-.019,rz-.106),x-11.2);
    float railLow=max(max(abs(p.y-1.72)-.016,abs(z-.62)-.019),x-10.7);
    float railPost=max(max(panel-.023,rz-.105),max(5.81-p.y,p.y-6.02));
    float cross=max(max(abs(fract(p.x/1.38+.5)-.5)*1.38-.036,abs(p.y-5.56)-.07),z-.84);
    d=min(min(d,arch),min(lower,cage)); d=min(d,min(strut,min(cross,min(railTop,min(railLow,railPost)))));
    r=uni(r,d,2.);
    float lamps=length(float3(abs(fract(p.x/2.76+.5)-.5)*2.76,p.y-6.12,z-.79))-.075;
    return uni(r,max(lamps,x-11.),3.);
}
float2 boat(float3 p,float2 r) {
    float b=box(p-float3(0,.66,0),float3(.56,.85,1.62));
    if(b>.18) return uni(r,b,0.);
    float w=.43*(1.-.75*pow(abs(p.z)/1.62,3.));
    float hull=max(max(abs(p.x)-w-(p.y-.04)*.32,abs(p.z)-1.57),abs(p.y-.075)-.17);
    r=uni(r,hull,16.);
    r=uni(r,box(p-float3(0,.22,.33),float3(.34,.055,.61)),16.);
    r=uni(r,capsule(p,float3(0,.16,.28),float3(0,1.37,.28),.026),16.);
    float sail=max(max(p.y-1.30,.43-p.y),max(p.z-.25,.36-p.z-p.y*.77));
    sail=max(sail,abs(p.x-.15*sin((p.z+.27)*4.3)*sin(p.y*2.7))-.024);
    return uni(r,sail,17.);
}
float2 river(float3 p) {
    float2 r=float2(70.,0.);
    float side=p.x<0.?8.75:6.8, x=abs(p.x);
    r=uni(r,max(side-.75-x,p.y-.33),6.);
    if(x>side-.36 && p.y<13.) {
        House h=riverHouse(p);
        r=home(h,r);
        float terrain=h.base-p.y;
        r=uni(r,max(-terrain,side-x),6.);
        // Bound each varying facade cell before crossing it into its neighbour.
        float cell=min(1.4-abs(abs(p.x)-side-(floor(max(0.,x-side)/2.8)+.5)*2.8),.91-abs(h.q.z));
        if(p.y<h.base+5.) r=uni(r,max(.075,cell+.12),0.);
    } else {
        r=uni(r,max(side-.36-x,p.y-12.),0.);
    }
    float3 tower=p-float3(15.15,.7,7.85);
    float bell=box(tower-float3(0,3.46,0),float3(.56,3.46,.57));
    bell=min(bell,roof(tower-float3(0,6.91,0),.63,.65));
    bell=min(bell,capsule(tower,float3(0,7.24,0),float3(0,7.60,0),.026));
    r=uni(r,bell,9.);
    if (p.y<6.65 && p.y>-.15 && abs(p.z)<2.7 && x<12.5) r=span(p,r);
    else r=uni(r,box(p-float3(0,3.1,0),float3(11.26,3.15,1.16)),0.);
    if(p.y<2.1 && x<6.5) {
        float3 q=p-float3(3.35,0,-8.25);
        q.xz=rot(q.xz,-.24); r=boat(q,r);
        q=p-float3(-2.8,0,9.3);
        q.xz=rot(q.xz,.51); r=boat(q,r);
    }
    return r;
}
float2 person(float3 p,float pose,float seed) {
    float pulse=sin(pose*3.14159+seed), turn=.12*pulse;
    p.x-=.045*pulse;
    p.xz=rot(p.xz,turn);
    float swing=.04*sin(pose*6.283185+seed), dip=.042*(1.+cos(pose*3.14159+seed));
    float y=1.34-dip;
    float step=sin(pose*1.5708+seed*3.1);
    float3 l=float3(-.15+.035*step,.06*sat(step),-.10-.072*step);
    float3 r=float3(.16-.04*step,.056*sat(-step),.10-.074*step);
    float3 lh=float3(-.10,.79+swing,0),rh=float3(.10,.79+swing,-.01);
    float3 lk=(l+lh)*.5+float3(-.027,.049,-.095),rk=(r+rh)*.5+float3(.015,.053,-.075);
    float left=min(capsule(p,l+float3(0,.12,0),lk,.077),capsule(p,lk,lh,.099));
    float right=min(capsule(p,r+float3(0,.12,0),rk,.078),capsule(p,rk,rh,.101));
    float2 s=float2(min(left,right),11.+seed);
    s=uni(s,min(ell(p-l-float3(0,.077,-.056),float3(.104,.076,.166)),
                  ell(p-r-float3(0,.077,-.056),float3(.106,.076,.166))),15.);
    float jacket=capsule(p,float3(0,.79+swing,0),float3(0,y-.20,0),.182);
    jacket=max(jacket,(abs(p.z)-.145)*.94);
    float lift=sat(.5+.75*sin(pose*1.57+seed*3.2));
    float3 ls=float3(-.16,y-.15,0),rs=float3(.16,y-.15,0);
    float3 le=float3(-.265,y-.31-.08*pulse,-.018),re=float3(.28,y-.27,.012);
    float3 lw=float3(-.26-.16*lift,y-.49+.50*lift,-.11-.11*lift);
    float3 rw=float3(.29+.06*pulse,y-.44+.2*(1.-lift),-.14);
    jacket=min(jacket,min(capsule(p,ls,le,.075),capsule(p,le,lw,.065)));
    jacket=min(jacket,min(capsule(p,rs,re,.078),capsule(p,re,rw,.065)));
    s=uni(s,jacket,11.+seed);
    s=uni(s,ell(p-float3(0,y+.024,-.017),float3(.112,.147,.106)),14.);
    if(seed!=0.) s=uni(s,ell(p-float3(0,y+.045,-.109),float3(.103,.023,.033)),18.);
    s=uni(s,min(length(p-lw)-.059,length(p-rw)-.059),14.);
    s=uni(s,ell(p-float3(0,y+.107,.028),float3(.138,.113,.133)),10.);
    s=uni(s,ell(p-float3(0,y+.096,-.095),float3(.137,.031,.124)),10.);
    return s;
}
float2 alley(float3 p,float beat,bool crew) {
    float2 s=float2(p.y,6.);
    if(abs(p.x)>1.3) {
        House h=alleyHouse(p);
        s=home(h,s);
        if(p.y<6.7) s=uni(s,max(.075,1.2-abs(h.q.z)+.065),0.);
        float ledge=box(h.q-float3(-1.16,1.05,0),float3(.09,.07,1.17));
        if(h.seed>.46) s=uni(s,ledge,9.);
    } else s=uni(s,1.78-abs(p.x),0.);
    float z=(p.z-.2)/3.7;
    float3 q=float3(p.x,p.y-(3.65+.14*p.x*p.x),(fract(z+.5)-.5)*3.7);
    float wire=length(q.yz)-.014;
    s=uni(s,max(wire,abs(p.x)-2.15),2.);
    q.x=(fract(q.x/.39+.5)-.5)*.39;
    if(abs(p.x)<2.02) s=uni(s,length(q-float3(0,-.064,0))-.046,3.);
    if(crew) {
        float3 a=p-float3(-.99,0,3.63), b=p-float3(.02,0,3.35), c=p-float3(1.04,0,3.75);
        float bound=box(p-float3(0,.85,3.55),float3(1.62,1.,.51));
        if(bound<.25) {
            a.xz=rot(a.xz,-.24); c.xz=rot(c.xz,.27);
            float2 d=person(a,beat,0.);
            if(d.x<s.x) s=d;
            d=person(b,beat,1.); if(d.x<s.x) s=d;
            d=person(c,beat,2.); if(d.x<s.x) s=d;
        } else s=uni(s,bound,0.);
    }
    return s;
}
float2 world(float3 p,int scene,float beat) {
    return scene==1 || scene==3 ? alley(p,beat,scene==3) : river(p);
}
struct Hit { float t; float m; };
Hit trace(float3 p,float3 d,int sc,float b,float limit,int steps) {
    float t=.0;
    for(int i=0;i<steps;i++) {
        float2 h=world(p+d*t,sc,b);
        if(h.x<max(.0018,t*.0007) && h.y>.5) return {t,h.y};
        t+=max(.026,h.x*.91);
        if(t>limit) break;
    }
    return {limit,0.};
}
float3 normal(float3 p,int sc,float b,float eps) {
    float3 n=0.;
    for(int i=0;i<4;i++) {
        float3 e=.57735027*float3(i==0||i==3?1.:-1.,i==1||i==3?1.:-1.,i==2||i==3?1.:-1.);
        float2 h=world(p+e*eps,sc,b);
        n+=e*h.x;
    }
    return normalize(n+float3(0,1e-5,0));
}

float3 sky(float3 d,int sc,bool reflected) {
    float3 sun=sc==5?normalize(float3(.39,.23,-.88)):normalize(float3(.15,.295,.955));
    if(sc==1 || sc==3) sun=normalize(float3(-.13,.37,1.));
    float up=sat(d.y), angle=acos(clamp(dot(d,sun),-1.,1.));
    float3 hue=sc==5?float3(1.32,.37,.11):float3(.77,.15,.25);
    float3 col=mix(float3(.21,.105,.28),float3(.016,.039,.135),pow(up,.39));
    col+=hue*exp(-angle*3.6)*.51;
    col+=float3(.54,.18,.135)*exp(-abs(d.y-.025)*22.)*.28;
    float2 plane=float2(atan2(d.x,d.z),d.y);
    float cloud=noise(plane*float2(12.,60.)+float2(up*6.,7.));
    cloud=smoothstep(.43,.69,cloud*.74+.26*noise(plane*float2(37.,155.)));
    col=mix(col,col*float3(.46,.51,.69)+hue*.12*exp(-angle*3.),cloud*.58*smoothstep(.01,.14,up));
    float2 g=plane*245.;
    float rnd=hash2(floor(g));
    float star=smoothstep(.985,.999,rnd)*(1.-smoothstep(.06,.22,length(fract(g)-.5)));
    col+=float3(.42,.64,1.)*star*smoothstep(.10,.52,up)*1.8;
    float radius=sc==5?.084:.105;
    float edge=max(reflected?.007:.0014,fwidth(angle)*.70);
    float disc=1.-smoothstep(radius-edge,radius+edge,angle);
    float2 moon=float2(dot(d,normalize(cross(float3(0,1,0),sun))),d.y-sun.y)/radius;
    float rim=exp(-abs(angle-radius)*110.);
    float stripe=.74+.26*smoothstep(-.40,.29,sin((moon.y+.09*moon.x)*49.));
    float crater=noise(moon*11.+5.)*.17+noise(moon*3.)*.28;
    float3 moonColor=mix(float3(1.80,.28,.15),float3(2.40,1.18,.48),sat(.52+moon.y*.66));
    moonColor*=stripe*(.67+crater);
    col=mix(col,moonColor,disc);
    col+=rim*hue*.26;
    float orb=length(moon-float2(-.83,.56));
    col+=float3(.62,.27,.15)*exp(-orb*30.);
    return col;
}
float line(float x,float at,float width) { return 1.-smoothstep(width,width+.009,abs(x-at)); }
float3 facade(float3 p,float3 n,int sc) {
    House h=sc==1||sc==3?alleyHouse(p):riverHouse(p);
    float k=h.seed;
    float3 paint=mix(float3(.63,.225,.087),float3(.96,.63,.24),sat(k*2.5));
    if(k>.40) paint=mix(float3(.071,.33,.41),float3(.56,.68,.69),sat((k-.4)*2.6));
    if(k>.78) paint=mix(float3(.65,.155,.20),float3(.91,.50,.40),sat((k-.78)*5.));
    float strip=abs(n.x)>.55?h.q.z:h.q.x;
    float2 m=float2(strip*(sc==1||sc==3?1.23:1.55),h.q.y/ .67);
    float2 cell=fract(m+float2(.5,.03))-.5;
    float plaster=noise(p.xz*12.+p.y*5.)*.12+noise(float2(strip,p.y)*38.)*.08;
    float mortar=line(fract(m.y),.004,.016)+line(fract(m.y),.083,.012);
    float tile=sin((strip+p.y)*63.)*sin((strip-p.y)*63.);
    if(k>.39 && k<.69) plaster+=tile*.14+line(fract(p.y*13.),.04,.015)*.16;
    float surround=(1.-smoothstep(.288,.31,abs(cell.x)))*(1.-smoothstep(.357,.39,abs(cell.y)));
    float glass=(1.-smoothstep(.202,.224,abs(cell.x)))*(1.-smoothstep(.277,.309,abs(cell.y-.016)));
    float bar=line(cell.x,0.,.019)+line(cell.y,-.084,.020);
    float active=hash(dot(floor(m+float2(.5,.03)),float2(17.3,1.41))+k*71.);
    float3 window=mix(float3(.021,.043,.075),float3(1.65,.65,.16),smoothstep(.38,.85,active));
    window*=1.-sat(bar)*.76;
    float sill=line(cell.y,-.343,.035)*(1.-smoothstep(.32,.357,abs(cell.x)));
    float rail=(1.-smoothstep(.30,.34,abs(cell.x)))*step(-.325,cell.y)*step(cell.y,-.095);
    float wrought=line(fract(cell.x*17.),.5,.09)*rail+line(cell.y,-.10,.012)*rail;
    float3 col=mix(paint*(.78+plaster)+mortar*.11,float3(.66,.62,.52),surround*.86);
    col=mix(col,window,glass);
    col=mix(col,float3(.62,.58,.53),sill);
    col=mix(col,float3(.066,.080,.13),sat(wrought)*step(.30,k)*.89);
    float basement=1.-smoothstep(.1,.24,h.q.y);
    col=mix(col,float3(.26,.26,.30)*(.75+plaster),basement);
    return col;
}
float pavement(float2 xy) {
    float2 q=xy*float2(9.,10.);
    q.x+=.5*floor(q.y);
    float2 f=abs(fract(q)-.5);
    float edge=smoothstep(.428,.495,max(f.x,f.y));
    return (.41-edge*.20)*( .81+hash2(floor(q))*.27);
}
float spot(float2 p,float2 c,float a) { return exp(-dot(p-c,p-c)*a); }
float3 surface(float3 p,float3 d,float3 n,float m,int sc,float beat,bool reflected) {
    float3 albedo=float3(.28,.35,.40), emission=0.;
    if(m==2.) {
        float wear=noise(float2(p.x+p.z,p.y)*16.);
        albedo=mix(float3(.045,.15,.25),float3(.20,.40,.48),wear*.61);
        emission=float3(.09,.28,.34)*pow(sat(1.+dot(n,d)),2.)*.52;
        if(abs(p.y-1.43)<.05 || abs(p.y-5.84)<.045) {
            float chasing=exp(-abs(fract(p.x*.081-beat*.125+.5)-.5)*15.);
            emission+=float3(.76,.25,.068)*(.63+bounce(beat)*.48)+float3(.28,.99,1.68)*chasing*.75;
        }
    }
    if(m==3.) emission=float3(3.0,1.54,.56);
    if(m==4.) {
        albedo=facade(p,n,sc);
        emission=max(albedo-float3(.78,.48,.16),0.)*float3(1.0,.62,.34);
    }
    if(m==5.) {
        float f=abs(fract((p.x+p.y)*11.+.55*floor(p.z*18.))-.5);
        albedo=float3(.44,.13,.076)*(.7+f*.42+noise(p.xz*34.)*.22);
    }
    if(m==6.) {
        float a=pavement(p.xz);
        float sweep=sin(p.z*4.3+sin(p.x*3.)*.86);
        albedo=float3(.25,.36,.48)*(.48+a);
        if(sc==1||sc==3) {
            float path=smoothstep(.10,.27,abs(p.x))*(1.-smoothstep(1.08,1.40,abs(p.x)));
            albedo+=float3(.36,.245,.14)*smoothstep(.23,.74,sweep)*path*.36;
            albedo*=1.-.52*(spot(p.xz,float2(-.99,3.63),11.)+spot(p.xz,float2(.02,3.35),10.)+spot(p.xz,float2(1.04,3.75),11.))*float(sc==3);
        } else {
            float promenade=1.-smoothstep(.02,.068,abs(abs(p.x)-(p.x<0.?8.10:6.15)));
            albedo+=float3(.37,.29,.15)*promenade;
        }
    }
    if(m==9.) albedo=float3(.48,.46,.39)*(.80+noise(float2(p.y,p.x+p.z)*16.)*.25);
    if(m==10.) albedo=float3(.057,.086,.14);
    if(m>=11.&&m<=13.) {
        albedo=m==12.?float3(.56,.138,.093):m==11.?float3(.095,.27,.38):float3(.33,.31,.16);
        albedo*=p.y>.77?1.:.34;
        float center=m==11.?-1.03:m==12.?.02:1.03;
        float trim=line(abs(p.x-center),p.y>.74?.162:.128,.019);
        albedo=mix(albedo,float3(.72,.79,.78),trim*.77);
        albedo+=float3(.30,.22,.11)*line(abs(p.x-center),.023,.008)*smoothstep(.78,.96,p.y);
    }
    if(m==14.) albedo=float3(.53,.247,.145);
    if(m==15.) albedo=float3(.64,.66,.68);
    if(m==16.) albedo=mix(float3(.14,.060,.038),float3(.42,.23,.13),.50+.32*sin(p.y*151.)+.14*noise(p.xz*53.));
    if(m==17.) albedo=float3(.78,.68,.44)*(.84+.11*noise(p.yz*43.)+.06*sin(p.y*97.));
    if(m==18.) { albedo=float3(.032,.070,.11); emission=float3(.15,.43,.48)*sat(n.x)*.37; }
    float3 key=normalize(float3(-.61,.68,-.46));
    float sun=sat(dot(n,key)),side=sat(dot(n,normalize(float3(.59,.19,.72))));
    float3 col=albedo*(float3(.25,.31,.52)+float3(1.,.66,.47)*sun*.85+float3(.48,.16,.34)*side*.55);
    if(sc==1||sc==3) {
        float orb=exp(-abs(p.z-5.)*.33);
        float3 top=normalize(float3(.27,1.,.18)), back=normalize(float3(-.16,.22,1.));
        col=albedo*(float3(.21,.30,.45)+float3(.13,.74,.91)*sat(dot(n,top))*.38+
           float3(1.22,.47,.12)*sat(dot(n,back))*(.36+orb*.82)+float3(.89,.36,.26)*sat(-n.z)*.46);
        float lamps=exp(-abs(p.y-3.68)*1.7)*(.6+.4*cos(p.z*1.7));
        col+=albedo*float3(.96,.52,.27)*lamps*.65;
        if(m==4.) col*=mix(.65,1.16,smoothstep(.04,3.1,p.y));
        if(m==6. && sc==3) {
            float glow=spot(p.xz,float2(-1.32,3.84),.55);
            col+=float3(.07,.18,.27)*glow+float3(.21,.066,.015)*spot(p.xz,float2(.85,5.9),.48);
        }
        if(sc==3 && m>=10.) {
            float rim=pow(sat(1.+dot(n,d)),3.2);
            col+=mix(float3(.14,.64,1.35),float3(1.55,.47,.11),sat(.5+n.x))*rim*.73;
        }
    }
    return col+emission;
}
float3 shade(Hit h,float3 o,float3 d,int sc,float beat,bool reflect) {
    if(h.m<.5) return sky(d,sc,reflect);
    float3 p=o+d*h.t;
    float3 n=normal(p,sc,beat,max(.005,h.t*.0014));
    float3 c=surface(p,d,n,h.m,sc,beat,reflect);
    float fog=1.-exp(-h.t*(sc==1||sc==3?.020:.022));
    float3 air=sc==1||sc==3?float3(.105,.103,.188):float3(.205,.105,.19);
    if(sc==5) air=float3(.25,.103,.132);
    return mix(c,air,fog*.80);
}
float3 cameraRay(float3 o,float3 focus,float2 uv,float zoom,float roll) {
    float3 f=normalize(focus-o),r=normalize(cross(f,float3(0,1,0))),up=cross(r,f);
    uv=rot(uv,roll);
    return normalize(f*zoom+r*uv.x+up*uv.y);
}
float3 riverShot(float2 uv,int scene,float p,float beat) {
    float3 o,f; float zoom=1.48,roll=0.;
    float e=p*p*(3.-2.*p);
    if(scene==0) {
        o=mix(float3(-3.55,2.86,-17.8),float3(-1.9,1.58,-13.1),e);
        f=float3(1.8,3.10,1.7); zoom=1.47;
    } else if(scene==2) {
        o=mix(float3(-7.3,2.00,-4.55),float3(5.35,2.87,2.38),p);
        o.y+=sin(p*pi)*.18;
        f=mix(float3(4.5,4.52,.40),float3(9.2,4.59,-3.9),p);
        zoom=1.29; roll=sin(p*pi)*.075;
    } else {
        o=mix(float3(-2.2,3.65,14.7),float3(1.55,7.4,17.4),e);
        f=mix(float3(2.7,2.75,-1.0),float3(1.3,3.56,-2.5),p);
        zoom=1.48; roll=-.025*(1.-p);
    }
    float3 d=cameraRay(o,f,uv,zoom,roll);
    float water=d.y<-.001 ? (o.y+.045)/(-d.y) : 100.;
    Hit h=trace(o,d,scene,beat,min(65.,water),102);
    if(h.m>.5 || water>65.) return shade(h,o,d,scene,beat,false);
    float3 wp=o+d*water;
    float a=sin(dot(wp.xz,float2(6.7,3.9))-beat*1.38), b=sin(dot(wp.xz,float2(8.9,-6.2))+beat*1.06);
    float c=sin(wp.z*18.+wp.x*2.4-beat*1.8);
    float3 n=normalize(float3(a*.036+c*.014,1.,b*.044+c*.024)*float3(1.,1.+water*.020,1.));
    float3 q=reflect(d,n); q.y=max(q.y,.023);
    wp.y=.055;
    Hit g=trace(wp,q,scene,beat,39.,62);
    float3 re=shade(g,wp,q,scene,beat,true);
    float fres=pow(1.-sat(dot(-d,n)),2.5);
    float3 sun=scene==5?normalize(float3(.39,.23,-.88)):normalize(float3(.15,.295,.955));
    float glint=pow(sat(dot(q,sun)),78.)*(.65+.35*a);
    float trim=.5+.5*sin(wp.z*17.+wp.x*3.6+beat*1.45);
    float3 deep=float3(.047,.105,.19)+float3(.044,.075,.09)*trim*.22;
    return mix(deep,re*float3(.78,.78,.94),.46+.41*fres)+float3(1.09,.42,.18)*glint*.25;
}
float3 alleyShot(float2 uv,int scene,float p,float beat) {
    float3 o,f;
    if(scene==1) {
        o=float3(.49*sin(p*6.1),1.46+.16*sin(p*5.7),-2.6+p*13.8);
        f=o+float3(.49*sin(p*5.4+1.),.43+.32*sin(p*pi),5.);
    } else {
        o=mix(float3(-.64,.77,.13),float3(.51,1.28,1.11),p);
        o.x+=.12*sin(p*9.);
        f=float3(.03,1.01,3.48);
    }
    float3 d=cameraRay(o,f,uv,scene==3?1.23:1.30,scene==1?.032*sin(p*9.):0.);
    Hit h=trace(o,d,scene,beat,44.,112);
    float3 col=shade(h,o,d,scene,beat,false);
    if(scene==3) {
        float3 l=normalize(float3(-.24,.14,1.));
        float haze=pow(sat(dot(l,d)),23.)*(1.-exp(-h.t*.18));
        col+=float3(.39,.115,.058)*haze*(.63+bounce(beat)*.28);
    }
    return col;
}
float band(float x,float v,float width,float aa) { return 1.-smoothstep(width,width+aa,abs(x-v)); }
float3 ceramic(float2 p,float beat) {
    float2 id=floor(p),q=fract(p)-.5,corner=.5-abs(q);
    float r=length(q),a=atan2(q.y,q.x);
    float aa=clamp(max(length(dfdx(p)),length(dfdy(p)))*.60,.002,.095);
    float petal=.133+.115*cos(4.*a), inner=.093+.088*cos(4.*a+pi);
    float outer=band(r,petal,.022,aa),blue=band(r,inner,.016,aa);
    float flow=band(length(corner),.185+.048*sin(atan2(corner.y,corner.x)*8.),.015,aa);
    float diamond=band(abs(q.x)+abs(q.y),.47,.012,aa);
    float braid=band(length(corner),.275,.017,aa);
    float bead=1.-smoothstep(.014,.019+aa,length(abs(q)-float2(.285,.285)));
    float cross=band(min(abs(q.x),abs(q.y)),0.,.007,aa)*smoothstep(.263,.284,r)*(1.-smoothstep(.413,.433,r));
    float dot=1.-smoothstep(.029,.033+aa,r);
    float edge=1.-smoothstep(.014,.021+aa,min(corner.x,corner.y));
    float glaze=noise(p*19.)*.11+noise(p*63.)*.044;
    float glazeAxis=.5+.5*cos(q.x*13.+q.y*11.);
    float ink=sat(outer*.85+blue*.68+flow*.86+diamond*.45+braid*.76+bead+cross*.66+dot);
    float3 porcelain=float3(.91,.89,.73)*( .86+glaze+.07*hash2(id));
    float3 cobalt=mix(float3(.023,.055,.17),float3(.057,.28,.55),glazeAxis*.7);
    float3 col=mix(porcelain,cobalt,ink);
    col=mix(col,float3(.045,.067,.135),edge*.87);
    float wave=.5+.5*cos(length(p)*1.3-beat*3.14);
    return col+float3(1.05,.46,.072)*pow(wave,6.)*(outer*.36+dot*.50+cross*.29);
}
float3 tileShot(float2 uv,float p,float beat) {
    float2 q=rot(uv,.14*sin(p*5.6)+p*.32);
    float r=length(q),a=atan2(q.y,q.x);
    float fold=smoothstep(.105,.38,p)*(1.-smoothstep(.76,.97,p));
    float ripple=.052*sin(r*21.-beat*3.14)*(1.-fold);
    float2 flat=q*(3.25+3.3*p)+float2(0.,beat*.028);
    flat+=q*ripple;
    float2 tunnel=float2(a*2.54648,(.73+.06*bounce(beat))/(r+.058)-beat*.19);
    tunnel.x+=.59*sin(tunnel.y*.71)+beat*.025;
    float3 pl=ceramic(flat,beat);
    float3 tube=ceramic(tunnel,beat)*smoothstep(.016,.38,r)*(1.08-.32*sat(r));
    float sweep=fold-r*.13+.10*sin(a*4.+p*11.);
    float reveal=smoothstep(.33,.72,sweep);
    float3 c=mix(pl,tube,reveal);
    float ring=band(r,.51+.12*sin(beat*.41),.012,.025);
    c+=float3(.17,.48,1.16)*ring*reveal*(.25+bounce(beat)*.52);
    c*=.64+.46*exp(-r*r*1.1);
    return c;
}

fragment half4 imagePass(Vertex in [[stage_in]],constant Frame& frame [[buffer(0)]]) {
    float t=frame.time.x, chapter=min(floor(t*.075),5.0),p=clamp((t-chapter*(40./3.))*.075,0.,1.);
    float beat=t*2.4;
    int sc=int(chapter);
    float2 uv=(in.uv-.5)*float2(16./9.,-1.)*2.;
    uv*=1.-.007*bounce(beat);
    float3 c;
    if(sc==4) c=tileShot(uv,p,beat);
    else if(sc==1 || sc==3) c=alleyShot(uv,sc,p,beat);
    else c=riverShot(uv,sc,p,beat);
    return half4(half3(c),1.);
}
float3 grade(float3 x) {
    x=max(float3(0.),x);
    return clamp((x*(2.45*x+.052))/(x*(2.28*x+.32)+.21),0.,1.);
}
fragment half4 finish(Vertex in [[stage_in]],constant Frame& frame [[buffer(0)]],
                      texture2d<half> picture [[texture(0)]], texture2d<half> type [[texture(1)]]) {
    constexpr sampler s(coord::normalized,filter::linear,address::clamp_to_edge);
    float2 uv=(in.uv-.5)*frame.screen.xy+.5;
    if(any(uv<0.) || any(uv>1.)) return half4(.015,.018,.032,1.);
    float t=frame.time.x,part=min(floor(t*.075),5.0),p=t-part*(40./3.);
    float aspect=16./9.;
    float2 v=(uv-.5)*float2(aspect,1.);
    float transition=max(exp(-p*13.),exp(-(40./3.-p)*21.))*step(.5,part);
    float b=bounce(t*2.4);
    float split=.00049+.0026*transition;
    float3 c=float3(picture.sample(s,uv+float2(split,0)).r,picture.sample(s,uv).g,picture.sample(s,uv-float2(split,0)).b);
    float3 halo=0.;
    for(int j=0;j<6;j++) {
        float a=float(j)*pi/3.;
        float2 d=float2(cos(a)/aspect,sin(a))*.009;
        halo+=max(float3(picture.sample(s,uv+d).rgb)-.47,0.);
    }
    c+=halo*(.040+.013*b);
    c*=1.-dot(v,v)*.38;
    c=grade(c*.91);
    c+=float3(.06,.075,.107)*transition*(.37+.63*step(.5,fract(uv.y*39.+t*11.)));
    c=pow(max(c,0.),float3(.73,.73,.77));
    float grain=(hash2(uv*float2(991.,557.)+floor(t*60.)*float2(3.4,15.1))-.5);
    c+=grain*.041-smoothstep(.43,.64,abs(fract(uv.y*339.)-.5))*.019;
    float4 title=float4(type.sample(s,uv));
    float shadow=type.sample(s,uv-float2(.0023,.003)).a;
    float intro=smoothstep(.24,1.34,p)*(1.-smoothstep(5.8,7.2,p));
    if(part==0.) intro=smoothstep(.7,1.95,p)*(1.-smoothstep(8.4,10.4,p));
    if(part==5.) intro=smoothstep(3.4,5.5,p);
    float fade=smoothstep(.02,.84,t)*(1.-smoothstep(77.8,79.98,t));
    c*=1.-shadow*intro*.67;
    c=mix(c,title.rgb/max(title.a,.002),title.a*intro);
    c*=fade;
    return half4(half3(c),1.);
}
