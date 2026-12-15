#include <metal_stdlib>
using namespace metal;
constant float PI=3.14159265, TAU=6.2831853;
struct Frame { float2 size; float t; float unused; };
vertex float4 screen(uint id [[vertex_id]]) {
    return float4(id==1 ? 3.0:-1.0, id==2 ? 3.0:-1.0,0,1);
}
float sat(float v){return clamp(v,0.0,1.0);}
float sm(float a,float b,float v){return smoothstep(a,b,v);}
float2 rot(float2 p,float a){float c=cos(a), s=sin(a);return float2(c*p.x-s*p.y,s*p.x+c*p.y);}
float hash(float2 p){float3 q=fract(p.xyx*float3(.1031,.1030,.0973));q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
float noise(float2 p){float2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+float2(1,0)),f.x),mix(hash(i+float2(0,1)),hash(i+1.),f.x),f.y);}
float cloud(float2 p){float f=0.,a=.55;for(int j=0;j<4;j++){f+=a*noise(p);p=rot(p,.61)*2.04+19.;a*=.5;}return f;}
float3 stars(float2 uv,float scale,float seed){
    float2 g=uv*scale;float2 id=floor(g);
    float h=hash(id+seed);
    float2 p=fract(g)-(.18+.64*float2(hash(id+.3),hash(id-.6)));
    float s=exp(-dot(p,p)*100.)*sm(.91,1.,h);
    return mix(float3(.29,.50,.92),float3(1.,.75,.48),hash(id+.73))*s;
}
float3 space(float3 d){
    float2 uv=float2(atan2(d.x,d.z),asin(clamp(d.y,-1.,1.)));
    float band=exp(-abs(uv.y-.18*sin(uv.x*2.)-.08)*6.);
    float n=cloud(uv*5.+4.);
    return float3(.003,.006,.014)+band*(.08+n*.95)*n*n*float3(.10,.16,.28)
        +(stars(uv,85.,12.)*.80+stars(uv,144.,35.)*.32)*(.35+band);
}
float dunes(float2 p){
    return -1.6+.58*sin(.84*p.x+.38*p.y+.8*sin(p.y*.35))+.40*sin(p.y*.91+.53*p.x)+.33*noise(p*.6);
}
float3 land(float3 ro,float3 rd,float3 sky,float2 uv){
    float t=.1; float3 p;
    for(int j=0;j<78;j++){p=ro+rd*t;float h=p.y-dunes(p.xz);if(h<.005+.0009*t || t>48.)break;t+=max(.055,h*.76);}
    if(t>48. || p.y-dunes(p.xz)>.006+.001*t)return sky;
    float e=.017;float3 n=normalize(float3(dunes(p.xz-float2(e,0))-dunes(p.xz+float2(e,0)),2.*e,dunes(p.xz-float2(0,e))-dunes(p.xz+float2(0,e))));
    float shade=sat(dot(n,normalize(float3(.65,.23,.55))));
    float ripple=.5+.5*cos(p.z*58.+p.x*31.+4.*sin(1.7*p.x+p.z)+3.*noise(p.xz*.9));
    float3 c=mix(float3(.010,.012,.025),float3(.26,.095,.045),pow(shade,1.7))*(.72+.28*ripple*exp(-t*.056))*(.80+.35*noise(p.xz*4.));
    return mix(c,float3(.46,.19,.105)*(.65+.45*exp(-abs(uv.x-.4)*2.)),1.-exp(-t*.042));
}
float3 arrival(float2 uv,float t){
    float3 ro=float3(t*.056,.28,-1.+t*.22);
    float3 rd=normalize(float3(uv.x,uv.y+.105,1.43));
    float3 axis=normalize(float3(.27-.0025*t,.255,1.43)),ctr=axis*19.;float radius=3.58;
    float proj=dot(rd,ctr);float dist=length(cross(rd,ctr));float edge=dist-radius;
    float3 sky=space(rd)*(1.-.75*exp(-abs(rd.y)*5.));
    float horizon=exp(-max(rd.y,0.)*9.);
    sky+=horizon*float3(.61,.235,.12)+float3(.27,.095,.052)*exp(-abs(edge)*1.95);
    float front=1.e4;
    if(edge<0.){
        front=proj-sqrt(max(0.,radius*radius-dist*dist));
        float3 n=(rd*front-ctr)/radius;
        float lam=sat(dot(n,normalize(float3(-.72,.23,.68))));
        float lat=n.y+.16*n.x;float storm=cloud(float2(n.x*7.+t*.015,lat*22.));
        float stripe=.65+.26*sin(lat*48.+storm*5.)+.18*storm;
        sky=float3(.012,.017,.031)+pow(lam,.80)*stripe*float3(.80,.37,.19)
            +pow(1.-sat(dot(n,-rd)),5.)*float3(.32,.17,.10);
    }
    float3 normal=normalize(float3(-.24,.94,.32));float plane=dot(ctr,normal)/dot(rd,normal);
    if(plane>0. && plane<front){
        float3 q=rd*plane-ctr;float r=length(q)/radius;
        float mask=sm(1.24,1.28,r)*(1.-sm(2.04,2.1,r));
        float grain=.53+.22*sin(r*170.)+.11*sin(r*430.)+.15*noise(float2(r*66.,1.));
        float gap=1.-.94*exp(-pow((r-1.74)*42.,2.));
        float shadow=sm(-1.2,.8,q.x+q.y*.5);
        sky=mix(sky,float3(.91,.52,.30)*(.20+.80*shadow)*grain,mask*gap*.86);
    }
    sky=mix(sky,float3(.50,.21,.115),.72*exp(-abs(rd.y+.009)*16.));
    return rd.y<0. ? land(ro,rd,sky,uv) : sky;
}
// Each rib is intersected in its own plane. Front-to-back coverage
// preserves silhouettes and lets the fine luminous inlays follow the metal.
float2 path(float z){return float2(.95*sin(z*.13),.64*cos(z*.105));}
float3 passage(float2 uv,float beat){
    float z=beat*.76+1.4*sm(23.,31.,beat);float2 pos=path(z);
    float2 rd=rot(uv,.13*sin(z*.17))*.96+(path(z+4.)-pos)*.19;
    float3 color=0.;float trans=1.;
    for(int j=1;j<=48;j++){
        float idx=floor(z)+float(j),dz=idx-z;
        float2 p=pos+rd*dz-path(idx);
        p=rot(p,idx*.065+.25*sin(idx*.24));
        float a=atan2(p.y,p.x);float sec=TAU/8.;
        float side=cos(fmod(a+PI+sec*.5,sec)-sec*.5);
        float radius=length(p)*side;
        float rim=1.67+.12*sin(idx*.38);
        float d=radius-rim;float aa=.0012*dz;
        float ribMask=sm(-aa,.015+aa,d)*(1.-sm(.43,.45+aa,d));
        float wall=sm(.64,.68,d);
        float cover=max(ribMask,wall);
        float facet=.5+.5*cos(floor((a+PI+sec*.5)/sec)*sec-.4);
        float3 metal=mix(float3(.012,.022,.038),float3(.17,.24,.31),facet)*(.45+.55*exp(-max(0.,d)*13.));
        float slit=exp(-abs(d-.065)/(aa+.013));
        float cool=step(.49,fract(idx*.25))*.75;
        float3 lamp=mix(float3(2.9,.65,.14),float3(.25,1.4,1.8),cool);
        float teeth=sm(.01,.06,abs(sin(a*16.)))*(.5+.5*sm(-.4,.15,cos(a*4.+idx*.43)));
        float pulse=.80+.20*exp(-fract(beat)*4.);
        float3 rib=metal+lamp*(slit+.21*exp(-abs(d-.28)*60.))*teeth*pulse;
        float rail=exp(-abs(sin(a*12.))/.045);
        float panels=.5+.5*cos(a*32.+.12*sin(idx));
        float3 backing=float3(.012,.024,.036)*(.50+facet+.48*panels)+rail*lamp*.41;
        rib=mix(rib,backing,wall);
        rib=mix(rib,float3(.105,.081,.075),1.-exp(-dz*.023));
        color+=trans*(cover*rib+lamp*teeth*.030*exp(-abs(d-.065)*6.)*exp(-dz*.045));
        trans*=1.-cover;
        if(trans<.011)break;
    }
    return color+trans*(float3(.48,.205,.085)+float3(.22,.06,.02)*exp(-dot(rd,rd)*16.));
}
float2 relicDist(float3 p,float time){
    p.xz=rot(p.xz,time*.21);p.yz=rot(p.yz,.63+.19*sin(time*.27));p.xy=rot(p.xy,.24*time);
    float a=atan2(p.y,p.x);
    float2 q=float2(length(p.xy)-1.21,p.z);
    q=rot(q,-2.*a);
    float2 res=float2(10.,0.);
    for(int k=0;k<3;k++){
        q=rot(q,TAU/3.);float d=length(q-float2(.35,0))-(k==0?.184:.146);
        if(d<res.x)res=float2(d,float(k));
    }
    float hoop=length(float2(length(p.xz)-1.88,p.y))-.017;
    if(hoop<res.x)res=float2(hoop,3.);
    float core=length(p)-.42;
    if(core<res.x)res=float2(core,4.);
    return res;
}
float3 studio(float3 r){
    float3 c=mix(float3(.017,.030,.058),float3(.11,.18,.23),sat(r.y+.4));
    float strip=exp(-abs(r.y-.24-.33*r.x)*13.);
    c+=strip*float3(1.9,1.85,1.35);
    c+=pow(sat(dot(r,normalize(float3(.78,.32,-.64)))),9.)*float3(3.9,.91,.23);
    c+=exp(-abs(r.x+.49)*15.)*float3(.32,.88,1.4);
    return c;
}
float3 relic(float2 uv,float t,float beat){
    float3 ro=float3(0,0,5.25+.35*cos(t*.27));float3 rd=normalize(float3(uv, -1.50));
    float dist=0.;float2 hit;float3 p;float nearD=3.;
    for(int j=0;j<72;j++){
        p=ro+rd*dist;hit=relicDist(p,t);
        nearD=min(nearD,hit.x);
        if(hit.x<.0017 || dist>8.)break;
        dist+=max(.001,hit.x*.77);
    }
    float halo=exp(-2.2*length(uv-float2(.05,.06)));
    float3 bg=space(float3(rd.xy,-rd.z))*1.6+halo*float3(.095,.135,.17);
    if(hit.x>.002)return bg+float3(.045,.074,.086)*exp(-nearD*8.)*halo;
    float e=.002;float3 n=normalize(float3(relicDist(p+float3(e,0,0),t).x-relicDist(p-float3(e,0,0),t).x,relicDist(p+float3(0,e,0),t).x-relicDist(p-float3(0,e,0),t).x,relicDist(p+float3(0,0,e),t).x-relicDist(p-float3(0,0,e),t).x));
    float3 r=reflect(rd,n);
    float3 alloy=hit.y<.5 ? float3(.98,.52,.23) : (hit.y<1.5 ? float3(.53,.82,.96):float3(.91,.83,.64));
    float ao=.42+.58*sat(relicDist(p+n*.24,t).x/.24);
    float fres=pow(1.-sat(dot(n,-rd)),3.);
    float3 col=ao*(studio(r)*alloy*(.80+.35*fres)+.04*alloy*sat(n.y+.5));
    if(hit.y>3.5)col=studio(r)*.16+float3(1.,.40,.11)*pow(1.-sat(dot(n,-rd)),2.)*(1.3+.38*exp(-fract(beat)*3.));
    return col;
}
float3 disk(float3 p,float t,float3 normal){
    float r=length(p);float a=atan2(p.z,p.x);
    float shear=a+t*(.20+1.6/pow(max(r,1.),1.5))-.78*r;
    float2 wrap=float2(cos(shear),sin(shear));
    float storm=cloud(wrap*(2.+.55*r)+r*2.7);
    float spiral=.5+.5*sin(r*42.+8.*storm+4.*sin(shear*4.+r));
    float lace=.5+.5*sin(r*109.+storm*19.);
    float intensity=(.20+1.8*storm*storm)*(.48+.48*spiral+.16*lace);
    float temp=sat((r-2.)/5.);
    float3 gas=mix(float3(3.6,2.3,1.30),float3(1.25,.25,.055),sqrt(temp));
    gas*=mix(float3(.82,.98,1.30),float3(1.13,.77,.56),.5+.5*p.x/r);
    float boost=.63+1.0*sat(-p.x/r);
    return gas*intensity*boost*boost;
}
float3 eclipse(float2 uv,float t,float beat){
    float elev=.065+.28*sm(2.,16.,t)-.19*sm(16.,24.,t);float3 ro=16.*float3(0,sin(elev),cos(elev));
    float3 radial=normalize(ro),right=float3(1,0,0),up=cross(radial,right);
    float2 screenUV=rot(uv-float2(.06*sin(t*.12),.04*cos(t*.14)),-.075+.27*sm(2.,21.,t));
    float lens=1.48+1.99*sm(3.,21.,t);
    float3 rd=normalize(right*screenUV.x+up*screenUV.y-radial*lens);
    float3 plane=rd-radial*dot(rd,radial);
    float sint=max(length(plane),.00001);
    float3 tangent=plane/sint;
    float u=1./16.,v=-dot(rd,radial)*u/sint;
    // Integrate the Schwarzschild null orbit in its own plane.
    const float h=.066,s=.0659520944,c=.9978227905;
    float3 axis=radial,axisVel=tangent;
    float3 normal=normalize(float3(.035,1.,.025));
    float3 color=0.;float trans=1.;float3 outdir=rd;
    for(int j=0;j<122;j++){
        float vHalf=v+.5*h*(1.5*u*u-u),un=u+h*vHalf;
        float3 next=axis*c+axisVel*s;
        float y0=dot(axis,normal),y1=dot(next,normal);
        if(y0*y1<=0.){
            float k=y0/(y0-y1);float crossU=mix(u,un,k);
            if(crossU>.067 && crossU<.63){
                float3 p=normalize(mix(axis,next,k))/crossU;float r=length(p);
                float alpha=sm(1.62,2.24,r)*(1.-sm(5.5,12.,r))*.96;
                color+=trans*alpha*disk(p,t,normal);trans*=1.-alpha;
            }
        }
        if(un<.0005){outdir=normalize(mix(axis,next,sat(u/(u-un))));break;}
        axisVel=axisVel*c-axis*s;axis=next;
        if(un>1.){trans=0.;break;}
        u=un;v=vHalf+.5*h*(1.5*u*u-u);
    }
    float impact=sint*16./sqrt(1.-1./16.);
    // The local initial direction uses the orbit's Euclidean tangent.
    float ring=exp(-abs(impact-2.69)*21.);
    color+=trans*space(outdir);
    color+=float3(.56,.30,.15)*ring+float3(.065,.032,.016)*exp(-abs(impact-2.7)*1.7);
    return color;
}
float seg(float2 p,float2 a,float2 b){float2 d=b-a;return length(p-a-d*sat(dot(p-a,d)/dot(d,d)));}
float glyph(float2 p,int i){
    float d=9.;float2 a=float2(.10,.04),b=float2(.10,.96),c=float2(.72,.04),e=float2(.72,.96);
    if(i==0){d=min(seg(p,b,float2(.10,.33)),seg(p,e,float2(.72,.33)));if(p.y<=.33)d=min(d,abs(length(p-float2(.41,.33))-.31));}
    if(i==1){d=min(min(seg(p,a,b),seg(p,c,e)),min(seg(p,b,float2(.41,.41)),seg(p,float2(.41,.41),e)));}
    if(i==2 || i==3){
        d=min(seg(p,a,b),seg(p,b,float2(.48,.96)));
        d=min(d,seg(p,float2(.10,.51),float2(.48,.51)));
        if(p.x>=.48)d=min(d,abs(length(p-float2(.48,.735))-.225));
        if(i==2){d=min(d,seg(p,a,float2(.48,.04)));if(p.x>=.48)d=min(d,abs(length(p-float2(.48,.275))-.235));}
        else d=min(d,seg(p,float2(.44,.51),c));
    }
    if(i==4){d=min(seg(p,a,float2(.41,.96)),seg(p,float2(.41,.96),c));d=min(d,seg(p,float2(.21,.36),float2(.61,.36)));}
    return d;
}
float logo(float2 p,float aa){
    float d=9.;for(int i=0;i<5;i++){d=min(d,glyph(p-float2(float(i)*1.07,0),i));}
    return 1.-sm(.040-aa,.040+aa,d);
}
fragment float4 render(float4 pixel [[position]],constant Frame& f [[buffer(0)]]){
    float2 frame=float2(min(f.size.x,f.size.y*2.04),min(f.size.y,f.size.x/2.04));
    float2 uv=(pixel.xy-.5*f.size)/frame.y*float2(1.,-1.);
    if(abs(uv.y)>.5 || abs(uv.x)>1.02)return float4(.004,.006,.009,1);
    float t=f.t,beat=t*(116./60.), local;float3 col;
    if(beat<32.)col=arrival(uv,t);
    else if(beat<64.)col=passage(uv,beat-32.);
    else if(beat<96.)col=relic(uv,(beat-64.)*60./116.,beat);
    else col=eclipse(uv,(beat-96.)*60./116.,beat);
    float vignette=1.-.21*dot(uv,uv);
    col=max(float3(0),col*vignette);
    col=clamp(col*(2.51*col+.03)/(col*(2.43*col+.59)+.14),0.,1.);
    col=pow(col,float3(.455));
    float reveal=sm(0.,3.5,beat);
    for(int i=1;i<=3;i++){float cut=float(i)*32.;reveal*=.15+.85*sm(0.,.75,abs(beat-cut));}
    col*=reveal*(1.-sm(134.,140.,beat));
    float title=sm(2.,5.,beat)*(1.-sm(13.,16.,beat));
    float end=sm(135.,140.,beat)*(1.-sm(142.,144.,beat));
    float ink=title*logo((uv-float2(-.88,-.36))/.099,1./(frame.y*.099));
    ink+=end*logo((uv-float2(-.283,-.059))/.117,1./(frame.y*.117));
    col=mix(col,float3(.95,.90,.80),sat(ink));
    col+=(hash(pixel.xy+fract(t)*901.)-.5)*.021*reveal*(1.-sm(140.,144.,beat));
    return float4(col,1);
}
