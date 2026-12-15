#include <metal_stdlib>
using namespace metal;

struct U { float2 resolution; float time; float beat; };
struct V { float4 position [[position]]; float2 uv; };

vertex V vs(uint id [[vertex_id]]) {
    float2 p = float2((id << 1) & 2, id & 2);
    return { float4(p * 2.0 - 1.0, 0, 1), p };
}

float hash(float2 p) { return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }
float noise(float2 p) {
    float2 i = floor(p), f = fract(p); f = f*f*(3.0-2.0*f);
    return mix(mix(hash(i),hash(i+float2(1,0)),f.x),mix(hash(i+float2(0,1)),hash(i+1.0),f.x),f.y);
}
float sdBox(float2 p,float2 b) { float2 d=abs(p)-b; return length(max(d,0.0))+min(max(d.x,d.y),0.0); }
float line(float2 p,float2 a,float2 b,float w) {
    float2 q=p-a, v=b-a; return 1.0-smoothstep(w,w+0.002,length(q-v*clamp(dot(q,v)/dot(v,v),0.0,1.0)));
}
float glow(float d,float r) { return r/(abs(d)+r); }
float3 blend(float3 a,float3 b,float m) { return mix(a,b,clamp(m,0.0,1.0)); }

float3 skyline(float2 p,float t,float3 col) {
    float hill = 0.43 + 0.078*sin(p.x*3.4+0.8) + 0.027*sin(p.x*14.0);
    float2 cell=floor(float2(p.x*31.0,p.y*23.0));
    float r=hash(cell);
    float roof=hill + 0.038 + 0.045*hash(float2(cell.x,4.0)) + 0.018*sin(cell.x*1.7);
    float building=step(p.y,roof)*step(hill-0.18,p.y);
    float mortar=(1.0-smoothstep(0.0,0.025,fract(p.x*31.0)))*0.12;
    float3 wall=mix(float3(0.065,0.052,0.11),float3(0.23,0.12,0.14),r);
    wall=mix(wall,float3(0.26,0.25,0.23),hash(float2(cell.x,1.0))*0.25);
    col=blend(col,wall-mortar,building);
    float2 f=fract(float2(p.x*31.0,p.y*23.0));
    float win=step(0.28,f.x)*step(f.x,0.57)*step(0.22,f.y)*step(f.y,0.57)*building;
    float lit=step(0.38,hash(cell+7.0));
    col+=win*lit*float3(0.95,0.57,0.21);
    float tower=1.0-smoothstep(0.0,0.003,sdBox(p-float2(0.18,0.57),float2(0.018,0.14)));
    float tower2=1.0-smoothstep(0.0,0.003,sdBox(p-float2(0.82,0.56),float2(0.023,0.12)));
    col=blend(col,float3(0.08,0.06,0.12),tower+tower2);
    col+=line(p,float2(0.18,0.70),float2(0.18,0.77),0.002)*float3(0.8,0.45,0.2);
    return col;
}

float3 bridge(float2 p,float t,float3 col) {
    float3 iron=float3(0.12,0.17,0.22), lit=float3(0.92,0.46,0.22);
    float deck=1.0-smoothstep(0.0,0.004,sdBox(p-float2(0.50,0.405),float2(0.38,0.007)));
    float upper=1.0-smoothstep(0.0,0.003,sdBox(p-float2(0.50,0.525),float2(0.34,0.004)));
    float x=clamp((p.x-0.16)/0.68,0.0,1.0);
    float archY=0.405-0.128*sin(3.14159265*x);
    float arch=(p.x>0.16 && p.x<0.84)? 1.0-smoothstep(0.001,0.006,abs(p.y-archY)) : 0.0;
    float truss=0.0;
    for(int i=0;i<17;i++) {
        float xx=0.16+float(i)*0.0425;
        float yy=0.405-0.128*sin(3.14159265*float(i)/16.0);
        truss=max(truss,line(p,float2(xx,yy),float2(xx,0.405),0.0016));
        if(i<16) truss=max(truss,line(p,float2(xx,yy),float2(xx+0.0425,0.405),0.0011));
    }
    float pillars=0.0;
    for(int i=0;i<9;i++) {
        float xx=0.16+float(i)*0.085;
        pillars=max(pillars,line(p,float2(xx,0.525),float2(xx,0.414),0.0022));
    }
    float body=max(max(deck,upper),max(arch,max(truss,pillars)));
    col=blend(col,iron,body);
    col+=lit*(deck*0.52+arch*0.37+upper*0.28+truss*0.13);
    col+=float3(1.0,0.52,0.21)*glow(p.y-0.405,0.003)*step(0.16,p.x)*step(p.x,0.84)*0.06;
    return col;
}

float3 water(float2 p,float t,float3 col) {
    float surface=0.255+0.003*sin(p.x*34.0+t*1.5);
    if(p.y>surface) return col;
    float depth=surface-p.y;
    float ripple=sin(p.x*(75.0+depth*140.0)+t*(2.5+depth*2.0)+sin(p.y*50.0+t)*3.0);
    float wav=noise(float2(p.x*18.0+t*0.3,p.y*95.0-t*0.9));
    float3 sea=float3(0.018,0.047,0.091)+float3(0.025,0.025,0.05)*ripple;
    float moon=exp(-pow((p.x-0.77+0.035*ripple)/(.04+depth*.55),2.0));
    float city=0.28+0.72*noise(float2(p.x*43.0,p.y*7.0));
    float bridgeReflection=exp(-pow((p.x-0.50+0.028*ripple)/(.23+depth*.12),2.0));
    float stripes=pow(max(0.0,sin(p.y*230.0+wav*6.0+t*2.1)),8.0);
    sea+=float3(0.17,0.30,0.36)*moon*stripes;
    sea+=float3(0.52,0.22,0.085)*bridgeReflection*city*stripes*(1.0-depth);
    sea+=float3(0.045,0.22,0.31)*max(0.0,ripple)*0.2;
    return sea;
}

float3 person(float2 p,float x,float scale,float t,float3 col) {
    float2 q=(p-float2(x,0.115))/scale;
    float head=1.0-smoothstep(0.0,0.025,length(q-float2(0,0.35))-0.11);
    float hood=1.0-smoothstep(0.0,0.025,length(q-float2(0,0.34))-0.15);
    float body=1.0-smoothstep(0.0,0.025,sdBox(q-float2(0,0.02),float2(0.155,0.29)));
    float arms=max(line(q,float2(-0.13,0.20),float2(-0.25,-0.17),0.06),line(q,float2(0.13,0.20),float2(0.27,-0.13),0.06));
    float legs=max(line(q,float2(-0.08,-0.22),float2(-0.14,-0.55),0.06),line(q,float2(0.08,-0.22),float2(0.15,-0.55),0.06));
    float silhouette=max(max(hood,body),max(arms,legs));
    col=blend(col,float3(0.035,0.09,0.13),silhouette);
    float face=1.0-smoothstep(0.0,0.025,length(q-float2(0,0.34))-0.095);
    col=blend(col,float3(0.37,0.16,0.12),face*head);
    float eye=1.0-smoothstep(0.0,0.01,length(q-float2(0.055,0.36))-0.012);
    col+=eye*float3(0.85,0.84,0.71);
    float seam=line(q,float2(-0.02,0.26),float2(-0.02,-0.2),0.004);
    col+=seam*float3(0.0,0.51,0.62)*0.55;
    return col;
}

float3 fireworks(float2 p,float t,float3 col) {
    for(int k=0;k<4;k++) {
        float start=50.0+float(k)*5.5;
        float age=fmod(t-start,22.0);
        float active=step(0.0,t-start)*step(age,2.4);
        float2 center=float2(0.23+0.18*float(k),0.72+0.05*sin(float(k)*4.0));
        float2 d=p-center; float a=atan2(d.y,d.x), r=length(d);
        float radius=age*0.13;
        float spokes=pow(max(0.0,cos(a*15.0+float(k)*3.0)),36.0);
        float ring=exp(-pow((r-radius)/0.016,2.0))*spokes*exp(-age*0.35)*active;
        col+=ring*mix(float3(0.08,0.92,0.96),float3(1.0,0.37,0.18),float(k%2));
        col+=glow(r-radius,0.002)*spokes*active*float3(0.07,0.04,0.09);
    }
    return col;
}

fragment float4 fs(V v [[stage_in]],constant U& u [[buffer(0)]]) {
    float t=fmod(u.time,75.0);
    float2 p=v.uv;
    float aspect=u.resolution.x/u.resolution.y;
    p.x=(p.x-0.5)*aspect/1.7777778+0.5;
    float phase=fmod(t,25.0);
    float scene=floor(t/25.0);
    float pulse=pow(max(0.0,cos(u.beat*6.2831853)),18.0);
    p.x+=0.002*sin(p.y*90.0+t*3.0)*(0.2+scene*0.3);
    float n=noise(p*float2(4.0,5.0)+float2(t*0.01,0));
    float3 col=mix(float3(0.008,0.012,0.046),float3(0.24,0.063,0.105),pow(1.0-p.y,1.7));
    col+=float3(0.03,0.01,0.05)*n;
    float2 moonPos=float2(0.77,0.72);
    float moonDist=length((p-moonPos)*float2(1.0,1.08));
    col+=float3(0.25,0.38,0.43)*glow(moonDist-0.092,0.005)*0.31;
    col=blend(col,float3(0.84,0.78,0.64),1.0-smoothstep(0.087,0.092,moonDist));
    col-=float3(0.13,0.11,0.09)*noise(p*90.0)*step(moonDist,0.09);
    float2 starCell=floor(p*float2(180.0,90.0));
    float star=step(0.987,hash(starCell))*pow(max(0.0,sin(t*2.0+hash(starCell)*20.0)),2.0)*step(0.48,p.y);
    col+=star*float3(0.45,0.72,0.84);
    col=skyline(p,t,col);
    col=bridge(p,t,col);
    col=water(p,t,col);
    col=person(p,0.24,0.24,t,col);
    col=person(p,0.69,0.21,t,col);
    float ground=1.0-smoothstep(0.09,0.12,p.y);
    col=blend(col,float3(0.035,0.027,0.048),ground);
    col+=float3(0.04,0.21,0.26)*line(p,float2(0.0,0.116),float2(1.0,0.116),0.002);
    if(scene>=1.0) {
        float2 tile=fract((p+float2(t*0.004,0.0))*13.0)-0.5;
        float az=abs(sin(atan2(tile.y,tile.x)*4.0+length(tile)*12.0-t*0.7));
        float pattern=pow(az,18.0)*smoothstep(0.1,0.3,p.y);
        col+=float3(0.03,0.18,0.23)*pattern*(0.2+0.8*sin(min(phase,12.0)*0.1));
        float neon=line(p,float2(0.05,0.83),float2(0.95,0.83),0.0015);
        col+=float3(0.0,0.36,0.46)*neon;
    }
    if(scene>=2.0) {
        col=fireworks(p,t,col);
        col+=float3(0.13,0.04,0.07)*pulse;
    }
    float grain=hash(floor(p*u.resolution)+floor(t*40.0))-0.5;
    col+=grain*0.028;
    float vignette=1.0-0.48*pow(length((p-0.5)*float2(1.0,1.0)),1.6);
    col*=vignette;
    col=pow(max(col,0.0),float3(0.82));
    return float4(clamp(col,0.0,1.0),1.0);
}
