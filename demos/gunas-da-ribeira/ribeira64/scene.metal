#include <metal_stdlib>
using namespace metal;
struct U { float2 res; float time; float unused; };
struct V { float4 pos [[position]]; float2 uv; };
vertex V vs(uint id [[vertex_id]]) {
    float2 p=float2((id<<1)&2,id&2);
    return {float4(p*2-1,0,1),p};
}
constant float PI=3.14159265;
float hash(float n){return fract(sin(n*127.1)*43758.5453);}
float hash2(float2 p){return fract(sin(dot(p,float2(127.1,311.7)))*43758.5453);}
float noise(float2 p){float2 i=floor(p),f=fract(p);f=f*f*(3-2*f);return mix(mix(hash2(i),hash2(i+float2(1,0)),f.x),mix(hash2(i+float2(0,1)),hash2(i+1),f.x),f.y);}
float box(float3 p,float3 b){float3 q=abs(p)-b;return length(max(q,0.0))+min(max(q.x,max(q.y,q.z)),0.0);}
float capsule(float3 p,float3 a,float3 b,float r){float3 v=p-a,w=b-a;return length(v-w*clamp(dot(v,w)/dot(w,w),0.0,1.0))-r;}
float2 nearer(float2 a,float2 b){return a.x<b.x?a:b;}
float2 rot(float2 p,float a){return float2(cos(a)*p.x-sin(a)*p.y,sin(a)*p.x+cos(a)*p.y);}

float2 map(float3 p,float t,bool people){
    float side=p.x>0?1.0:-1.0;
    float bx=abs(p.x)-(side>0?9.5:8.1);
    float row=clamp(floor(bx/1.55),0.0,6.0),col=clamp(floor((p.z+.95)/1.9),-12.0,25.0);
    float2 m=float2(100,1);
    // Neighboring cells keep the distance field conservative at changing roof heights.
    for(int iz=-1;iz<=1;iz++)for(int ix=-1;ix<=1;ix++){
        float rr=clamp(row+ix,0.0,6.0),cc=clamp(col+iz,-12.0,25.0);
        float3 q=float3(bx-(rr+.5)*1.55,p.y,p.z-cc*1.9);
        float rnd=hash(rr*18.1+cc*4.7+side*7);
        float h=1.5+rnd*2.7+rr*.62;
        float d=box(q-float3(0,h*.5,0),float3(.71,h*.5,.86));
        m=nearer(m,float2(d,1));
        float roof=box(float3(q.x,(q.y-h-.28)+abs(q.z)*.58,q.z),float3(.76,.11,.96))*.8;
        m=nearer(m,float2(roof,2));
    }
    m=nearer(m,float2(box(float3(abs(p.x)-11.0,p.y+.5,p.z),float3(5, .55,65)),4));
    // Two parabolic steel ribs, upper and lower decks, radial uprights.
    float3 b=p-float3(0,0,10);
    float arch=(abs(b.y-(5.3-.073*b.x*b.x))/sqrt(1+.0213*b.x*b.x)-.085);
    arch=max(arch,abs(b.x)-8.55);
    arch=max(arch,abs(abs(b.z)-.59)-.065);
    float bridge=min(box(b-float3(0,5.48,0),float3(9.0,.085,.83)),box(b-float3(0,1.15,0),float3(8.7,.065,.75)));
    bridge=min(bridge,arch);
    float lim=5.3-.073*b.x*b.x;
    float post=max(abs(fract((b.x+.4)/.8)*.8-.4)-.025,max(b.y-5.48,lim-b.y));
    post=max(post,abs(abs(b.z)-.59)-.034);
    post=max(post,abs(b.x)-8.5);
    bridge=min(bridge,post);
    float diag=abs(abs(fract((b.x+.4)/.8)*.8-.4)-(b.y-1.15)*.37)-.025;
    diag=max(diag,max(b.y-5.45,lim-b.y));
    diag=max(diag,abs(abs(b.z)-.59)-.025);
    diag=max(diag,abs(b.x)-8.5);
    bridge=min(bridge,diag);
    // Lower-deck lattice and railings.
    float rails=box(float3(b.x,b.y-1.44,abs(b.z)-.72),float3(8.75,.012,.014));
    bridge=min(bridge,rails);
    float under=box(float3(b.x,b.y-1.04,fract((b.z+.1)/.4)*.4-.2),float3(8.7,.032,.025));
    bridge=min(bridge,max(under,abs(b.z)-.8));
    m=nearer(m,float2(bridge,3));
    // Lamps along the granite quay.
    float3 l=float3(abs(p.x)-6.45,p.y,fract((p.z+1)/4.0)*4.0-2);
    m=nearer(m,float2(capsule(l,float3(0,0,0),float3(0,1.9,0),.025),3));
    m=nearer(m,float2(box(l-float3(0,1.94,0),float3(.10,.10,.10)),8));
    if(people && abs(p.z-4.3)<3.7 && abs(p.x-7.15)<1.2 && p.y<2.8){
        float3 v=float3(p.z-4.3,p.y,p.x-7.15);
        float id=clamp(round(v.x/1.4),-1.0,1.0);
        v.x-=id*1.4;
        v.z-=abs(id)*.22;
        float beat=t*140/60;
        v.y-=.04+.045*sin(beat*PI*2+id*1.7);
        v.xz=rot(v.xz,.12*sin(beat*PI+id));
        float lean=.08*sin(beat*PI+id*2);
        float suit=box(v-float3(lean,1.08,0),float3(.25,.33,.15))-.055;
        float3 hip=float3(0,.78,0);
        float3 kneeL=float3(-.18+lean,.42,-.07),kneeR=float3(.18+lean,.44,.06);
        suit=min(suit,capsule(v,hip+float3(-.12,0,0),kneeL,.12));
        suit=min(suit,capsule(v,hip+float3(.12,0,0),kneeR,.12));
        suit=min(suit,capsule(v,kneeL,float3(-.23,.12,-.01),.095));
        suit=min(suit,capsule(v,kneeR,float3(.26,.12,.02),.095));
        float3 el=float3(-.43,1.0+.15*sin(beat*PI+id),-.04);
        float3 er=float3(.42,1.1+.18*cos(beat*PI+id),-.07);
        float3 handL=el+float3(-.10,.16,-.23),handR=er+float3(.0,.18,-.22);
        suit=min(suit,capsule(v,float3(lean-.24,1.31,0),el,.095));
        suit=min(suit,capsule(v,el,handL,.08));
        suit=min(suit,capsule(v,float3(lean+.24,1.31,0),er,.095));
        suit=min(suit,capsule(v,er,handR,.08));
        m=nearer(m,float2(suit,5+id*.05));
        float face=length((v-float3(lean,1.65,-.01))*float3(1,1.12,1))-.19;
        face=min(face,min(length(v-handL)-.085,length(v-handR)-.085));
        m=nearer(m,float2(face,6));
        float cap=length((v-float3(lean,1.76,.01))*float3(1,1.5,1))-.205;
        cap=min(cap,box(v-float3(lean,1.765,-.18),float3(.19,.025,.13)));
        m=nearer(m,float2(cap,5));
        float shades=box(v-float3(lean,1.69,-.177),float3(.155,.043,.028));
        m=nearer(m,float2(shades,3));
        float shoe=min(box(v-float3(-.23,.08,-.075),float3(.12,.07,.19)),box(v-float3(.26,.08,-.04),float3(.12,.07,.19)))-.025;
        m=nearer(m,float2(shoe,9));
        float3 c=v-float3(lean,1.27,-.235);
        float chain=length(float2(length(c.xy*float2(1,1.3))-.13,c.z))-.018;
        m=nearer(m,float2(chain,7));
    }
    return m;
}
float3 sky(float3 rd,float t){
    float night=smoothstep(12.0,35.0,t);
    float3 c=mix(float3(.025,.065,.17),float3(.004,.012,.045),night);
    c+=pow(max(1-abs(rd.y),0.0),5.0)*mix(float3(.7,.19,.12),float3(.09,.08,.23),night);
    float sun=length(rd.xy-float2(-.26,.19));
    c+=float3(1,.3,.16)*(.7*exp(-sun*sun*35)+.55*smoothstep(.058,.052,sun))*(1-night*.72);
    float2 st=rd.xz/max(rd.y+.05,.05)*120;
    float stars=step(.997,hash2(floor(st)))*pow(max(0.0,1-length(fract(st)-.5)*2),5.0);
    c+=stars*night*.8;
    float haze=noise(rd.xz*4.0+float2(t*.012,0));
    c+=float3(.12,.04,.14)*haze*pow(max(0.0,1-abs(rd.y)),8.0);
    return c;
}
float3 material(float3 p,float3 n,float id,float t){
    float3 light=normalize(float3(-.6,.9,-.3));
    float diff=max(dot(n,light),0.0);
    float3 al=float3(.22,.25,.29),emit=0;
    if(id<1.5){
        float side=p.x>0?1:-1;
        float row=floor((abs(p.x)-(side>0?9.5:8.1))/1.55),col=floor((p.z+.95)/1.9);
        float r=hash(row*18.1+col*4.7+side*7);
        al=mix(float3(.16,.3,.39),float3(.75,.35,.19),r);
        al=mix(al,float3(.62,.54,.35),step(.65,r));
        float2 w=abs(n.x)>.5?float2(p.z,p.y):float2(p.x,p.y);
        float2 grid=fract(w*float2(2.5,2.4));
        float win=step(.22,grid.x)*step(grid.x,.66)*step(.25,grid.y)*step(grid.y,.73);
        float lit=step(.24,hash2(floor(w*float2(2.5,2.4))));
        al*=1-.88*win;
        emit=float3(1,.52,.16)*win*lit*(.35+.4*hash2(floor(w*3)));
        // Painted blue ceramic strips and tiny balcony rails.
        float tiles=step(.7,r)*step(fract(p.y*.6),.26);
        al=mix(al,float3(.15,.32,.6)*(.65+.35*sin(p.z*40)*sin(p.y*40)),tiles*.75);
        float balcony=step(.91,fract(p.y*2.4))*step(.15,grid.x)*step(grid.x,.75);
        al*=1-.6*balcony;
    }else if(id<2.5){al=float3(.32,.08,.055)*(.8+.2*sin(p.z*45));}
    else if(id<3.5){al=float3(.095,.16,.19);emit=float3(.04,.23,.3)*.10;}
    else if(id<4.5){
        float2 v=float2(p.z,p.y)*float2(2,5);
        v.x+=floor(v.y)*.5;
        float mortar=step(.06,fract(v.x))*step(.07,fract(v.y));
        al=float3(.21,.22,.24)*(.6+.4*mortar);
        if(n.y>.5) al=float3(.26,.23,.26)*(.7+.3*noise(p.xz*15));
    }else if(id<5.5){
        al=float3(.025,.035,.075);
        float vx=p.z-4.3;
        vx-=clamp(round(vx/1.4),-1.0,1.0)*1.4;
        float stripe=step(.20,abs(vx))*step(abs(vx),.25);
        stripe=max(stripe,smoothstep(.018,.008,abs(abs(vx)*.55+p.y-1.24))*step(abs(vx),.2));
        al=mix(al,float3(.64,.69,.76),stripe*.65);
        emit=float3(.08,.27,.39)*.07;
    }else if(id<6.5){al=float3(.48,.27,.16);}
    else if(id<7.5){al=float3(1,.65,.14);emit=al*.23;}
    else if(id<8.5){al=float3(1,.65,.3);emit=al*3;}
    else {al=float3(.8,.85,.85);}
    float bounce=max(dot(n,normalize(float3(0,.3,1))),0.0);
    float3 c=al*(.18+diff*.9+float3(.07,.17,.27)*bounce)+emit;
    // Cyan and magenta light spill from the sound system.
    float pulse=.55+.45*exp(-fract(t*140/60)*5);
    c+=al*(float3(.04,.65,.9)*max(dot(n,normalize(float3(-1,1,-1))),0.0)+float3(1,.015,.25)*max(dot(n,normalize(float3(1,.3,1))),0.0))*pulse*.7;
    return c;
}
float3 trace(float3 ro,float3 rd,float t,bool people,int steps,float maxdist){
    float dist=.03;float2 hit;float3 p;
    for(int i=0;i<steps;i++){
        p=ro+rd*dist;
        hit=map(p,t,people);
        if(hit.x<.002*max(1.0,dist*.08)||dist>maxdist)break;
        dist+=hit.x*.85;
    }
    if(dist>maxdist||hit.x>.025)return sky(rd,t);
    float e=.004;
    float3 n=normalize(float3(1,-1,-1)*map(p+float3(e,-e,-e),t,people).x+float3(-1,-1,1)*map(p+float3(-e,-e,e),t,people).x+float3(-1,1,-1)*map(p+float3(-e,e,-e),t,people).x+float3(1,1,1)*map(p+float3(e,e,e),t,people).x);
    float ao=clamp(map(p+n*.16,t,people).x/.16,.35,1.0);
    float3 c=material(p,n,hit.y,t)*ao;
    return mix(c,sky(rd,t),1-exp(-dist*.021));
}
float3 world(float2 uv,float t,float beat){
    float3 ro,ta;
    if(t<41.14286){
        float a=t/41.14286;
        ro=float3(-3.2+sin(a*PI)*2.1,2.25+sin(a*4)*.65,-12+a*15);
        ta=float3(.3,2.1,10);
    }else if(t<68.57143){
        float a=(t-41.14286)/27.42857;
        ro=float3(3.9+.5*sin(a*5),1.2+.22*sin(a*7),2.6+a*2.8);
        ta=float3(7.15,1.0,4.3);
    }else if(t<96){
        float a=(t-68.57143)/27.42857;
        ro=float3(3.0*sin(a*5),2.8+1.4*sin(a*3),-5+a*27);
        ta=ro+float3(.3*cos(a*8),.4,8);
    }else{
        float a=(t-96)/13.71429;
        ro=float3(-3.8-a*3,3.8+a*3,-6-a*7);
        ta=float3(1,1.7,9);
    }
    float3 ww=normalize(ta-ro),uu=normalize(cross(ww,float3(0,1,0))),vv=cross(uu,ww);
    float lens=1.58;
    float roll=t>68.57&&t<96?.10*sin(t*.4):.015*sin(t*.31);
    uv=rot(uv,roll);
    float3 rd=normalize(ww*lens+uu*uv.x+vv*uv.y);
    float water=(-.30-ro.y)/rd.y;
    float3 col;
    if(rd.y<0 && water<80 && abs((ro+rd*water).x)<6.0){
        float3 p=ro+rd*water;
        // Cap scene tracing at the water, so quays still occlude the reflection.
        float dd=.03;float2 h=float2(1);bool found=false;
        for(int i=0;i<85;i++){
            h=map(ro+rd*dd,t,true);
            if(h.x<.003*max(1.0,dd*.08)){found=true;break;}
            dd+=h.x*.85;
            if(dd>water)break;
        }
        if(found)col=trace(ro,rd,t,true,100,water+.1);
        else{
            float2 w=p.xz;
            float wave=sin(w.x*5+w.y*3+t*2)*.012+sin(w.y*12-w.x*2-t*3)*.006;
            float3 normal=normalize(float3(wave,.9,.026*sin(w.y*8+t*2)));
            float3 reflected=trace(p+float3(0,.025,0),reflect(rd,normal),t,false,60,55);
            float fres=pow(1-max(dot(-rd,normal),0.0),3.0);
            col=mix(float3(.007,.045,.065),reflected,.45+.5*fres);
            float glimmer=pow(max(0.0,sin(w.y*21+t*2+sin(w.x*18))*sin(w.x*8-w.y*2)),18.0);
            col+=float3(.14,.42,.55)*glimmer*.13;
            float lane=exp(-abs(p.x+1.0)*.8)*pow(max(0.0,sin(w.y*16+t*1.8)),12.0);
            col+=float3(.7,.15,.07)*lane*.14;
        }
    }else col=trace(ro,rd,t,true,110,65);
    // Laser sheets and rising points become the final bridge passage.
    if(t>68.57143&&t<96){
        float a=(t-68.57143)/27.42857;
        float2 p=uv;
        float ray=pow(max(0.0,cos(atan2(p.y,p.x)*12+t*.3)),120.0);
        float rings=pow(max(0.0,sin(log(length(p)+.1)*18-t*4)),35.0);
        col+=float3(.02,.8,1)*ray*.2*smoothstep(0.0,.2,a);
        col+=float3(1,.015,.25)*rings*.16*smoothstep(.3,.8,a);
    }
    return col;
}
float3 azulejo(float2 p,float t){
    float2 c=p*5;
    float2 id=floor(c),q=fract(c)-.5;
    float r=length(q);
    float petal=abs(sin(atan2(q.y,q.x)*4+t*.1));
    float ink=smoothstep(.025,.006,abs(r-(.24+.085*petal)));
    ink=max(ink,smoothstep(.018,.004,abs(r-.43)));
    ink=max(ink,smoothstep(.016,.004,abs(q.x*q.y)-.018));
    float grout=step(.483,max(abs(q.x),abs(q.y)));
    float3 c0=mix(float3(.035,.12,.32),float3(.74,.82,.83),ink);
    return mix(c0,float3(.012,.025,.08),grout)*(.6+.4*noise(p*90));
}
float2 jewel(float3 p,float t){
    float z=p.z;
    p.xy=rot(p.xy,z*.13+t*.08);
    float angle=atan2(p.y,p.x),r=length(p.xy);
    float fold=cos(angle*8+z*.16);
    float radius=2.6+.32*fold+.12*sin(z*1.5-t*2);
    float wall=abs(r-radius)-.025;
    float plane=fract((z+1.25)/2.5)*2.5-1.25;
    float ring=length(float2(r-(2.15+.22*fold),plane))-.095;
    float spine=length(float2(r-2.1,sin(angle*8)*r*.125))-.038;
    return nearer(float2(wall,1),nearer(float2(ring,2),float2(spine,3)));
}
float3 tunnel(float2 uv,float t){
    float local=t-74;
    float pulse=exp(-fract(t*140/60)*5);
    float3 ro=float3(.28*sin(t*.4),.25*cos(t*.3),local*4.2);
    float2 pp=rot(uv,t*.12);
    float3 rd=normalize(float3(pp,1.4));
    float travel=.01,glow=0;float2 hit;float3 p;
    for(int i=0;i<80;i++){
        p=ro+rd*travel;
        hit=jewel(p,t);
        glow+=exp(-abs(hit.x)*30)*.005;
        if(hit.x<.002||travel>35)break;
        travel+=hit.x*.8;
    }
    float3 color=float3(.005,.01,.04);
    if(travel<35){
        float e=.004;
        float3 n=normalize(float3(jewel(p+float3(e,0,0),t).x-jewel(p-float3(e,0,0),t).x,jewel(p+float3(0,e,0),t).x-jewel(p-float3(0,e,0),t).x,jewel(p+float3(0,0,e),t).x-jewel(p-float3(0,0,e),t).x));
        float diffuse=max(0.0,dot(n,-rd));
        float angle=atan2(p.y,p.x);
        float spec=pow(max(0.0,dot(reflect(rd,n),normalize(float3(.3,.4,-1)))),24.0);
        float3 reflected=sky(reflect(rd,n),t)*2;
        if(hit.y<1.5){
            color=azulejo(float2(angle*1.5,p.z*.2),t)*(.18+.7*diffuse)+spec*float3(.2,.7,1);
        }else{
            float bands=.5+.5*sin(p.z*3+angle*12+t);
            color=float3(.9,.48,.08)*(.12+diffuse*.7)+reflected*float3(1,.7,.25)+spec*float3(2,1.3,.5);
            if(hit.y>2.5)color=mix(float3(.015,.6,1),float3(1,.015,.25),bands)*(.4+pulse*.8);
        }
        color*=exp(-travel*.055);
    }
    color+=float3(.03,.25,.5)*glow*(.5+pulse);
    // A star at the vanishing point anchors the accelerating rosette.
    color+=float3(.08,.32,.6)*.003/(.015+dot(uv,uv));
    return color;
}
float glyph(texture2d<float> atlas,sampler s,float2 uv,int row,float2 origin,float width){
    float2 p=(uv-origin)/float2(width,width/(row<2?6.6:16.0));
    if(any(p<0)||any(p>1))return 0;
    // Atlas is uploaded in top-down row order; screen coordinates point up.
    return atlas.sample(s,float2(p.x,(float(row)+1-p.y)/8.0)).r;
}
fragment float4 fs(V in [[stage_in]],constant U& u [[buffer(0)]],texture2d<float> atlas [[texture(0)]]){
    constexpr sampler samp(filter::linear,address::clamp_to_edge);
    float t=u.time;
    float beat=t*140/60,pulse=exp(-fract(beat)*6.0);
    float2 screen=in.uv;
    float2 uv=(screen-.5)*float2(u.res.x/u.res.y,1)*2;
    float aspect=u.res.x/u.res.y;
    float portal=smoothstep(74.0,77.0,t)*(1-smoothstep(89.0,93.5,t));
    float3 col=0;
    if(portal<.999)col=world(uv,t,beat);
    if(portal>.001)col=mix(col,tunnel(uv,t),portal);
    float intro=1-smoothstep(8.5,14.0,t);
    float2 tileuv=rot(uv,.10*sin(t*.2))*(1.0+.04*t);
    float3 tiles=azulejo(tileuv+float2(0,t*.045),t);
    float reveal=smoothstep(.0,.25,noise(uv*3+t*.08)-smoothstep(5.0,13.0,t));
    col=mix(col,tiles,intro*.8*reveal);
    // Cinematic grain, soft highlight bloom and a restrained anamorphic flare.
    col+=pow(max(col-.6,0.0),float3(1.7))*.16;
    float horizon=exp(-abs(uv.y+.12)*130)*.035;
    col+=float3(.04,.4,.7)*horizon;
    col=1-exp(-col*1.65);
    col=pow(max(col,0.0),float3(.91));
    col*=.55+.45*pow(max(0.0,16*screen.x*screen.y*(1-screen.x)*(1-screen.y)),.23);
    col+=(hash2(screen*u.res+fract(t)*332)-.5)*.021;
    float2 p=float2(screen.x,(screen.y-.5)/aspect+.5);
    float title=(1-smoothstep(12.0,14.0,t))*smoothstep(.5,2.5,t);
    title=max(title,smoothstep(96.0,99.0,t));
    if(title>.001){
        float slide=(1-title)*.05;
        float a=glyph(atlas,samp,p,0,float2(.10,.514+slide),.8);
        float b=glyph(atlas,samp,p,1,float2(.10,.411+slide),.8);
        float shadow=glyph(atlas,samp,p-float2(.003,-.003),0,float2(.10,.514+slide),.8)+glyph(atlas,samp,p-float2(.003,-.003),1,float2(.10,.411+slide),.8);
        col=mix(col,col*.18,clamp(shadow*title,0.0,1.0));
        float3 white=float3(.93,.94,.85),pink=float3(1,.16,.34);
        col=mix(col,white,a*title);
        col=mix(col,mix(white,pink,smoothstep(.42,.48,p.y)),b*title);
        float sub=glyph(atlas,samp,p,2,float2(.24,.376),.52);
        col=mix(col,float3(.2,.87,.94),sub*title);
        float rule=step(.10,p.x)*step(p.x,.9)*step(abs(p.y-.505),.00065);
        col=mix(col,float3(.27,.75,.86),rule*title*.5);
    }
    float chapter=0;int row=3;
    float since=0;
    if(t>=16&&t<27){since=t-16;row=3;chapter=smoothstep(0.0,1.0,since)*(1-smoothstep(8.0,10.0,since));}
    if(t>=42&&t<53){since=t-42;row=4;chapter=smoothstep(0.0,1.0,since)*(1-smoothstep(8.0,10.0,since));}
    if(t>=70&&t<81){since=t-70;row=5;chapter=smoothstep(0.0,1.0,since)*(1-smoothstep(8.0,10.0,since));}
    if(chapter>0){
        float a=glyph(atlas,samp,p,row,float2(.055,.327),.55);
        col=mix(col,float3(.89,.94,.91),a*chapter);
    }
    float footer=glyph(atlas,samp,p,6,float2(.055,.287),.41);
    float credits=glyph(atlas,samp,p,7,float2(.25,.337),.5);
    col=mix(col,float3(.23,.77,.84),footer*.8*(1-title));
    col=mix(col,float3(.8,.86,.83),credits*smoothstep(100.0,103.0,t));
    float progress=step(.055,screen.x)*step(screen.x,.055+.89*clamp(t/109.714286,0.0,1.0))*step(abs(screen.y-.076),.001);
    col+=float3(.08,.6,.72)*progress*.7;
    // Letterbox is independent of the window aspect ratio.
    float frame=step(abs(p.y-.5),.227);
    col*=frame;
    float fade=smoothstep(0.0,2.0,t)*(1-smoothstep(107.0,109.714286,t));
    return float4(col*fade,1);
}
