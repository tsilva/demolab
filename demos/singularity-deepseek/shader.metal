#include <metal_stdlib>
using namespace metal;

struct VOut { float4 pos [[position]]; float2 uv; };
struct U { float2 res; float t; };

vertex VOut vs(uint vid [[vertex_id]]) {
    float2 q = float2(float((vid << 1) & 2), float(vid & 2));
    VOut o;
    o.pos = float4(q * 2.0 - 1.0, 0.0, 1.0);
    o.uv = q;
    return o;
}

#define PI 3.14159265359
#define TAU 6.28318530718

// ---------------------------------------------------------------------------
// Small procedural toolbox
// ---------------------------------------------------------------------------
static float hash12(float2 p) {
    float3 p3 = fract(float3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}
static float hash13(float3 p3) {
    p3 = fract(p3 * 0.1031);
    p3 += dot(p3, p3.zyx + 31.32);
    return fract((p3.x + p3.y) * p3.z);
}
static float noise3(float3 x) {
    float3 i = floor(x), f = fract(x);
    f = f * f * (3.0 - 2.0 * f);
    float n000 = hash13(i + float3(0, 0, 0));
    float n100 = hash13(i + float3(1, 0, 0));
    float n010 = hash13(i + float3(0, 1, 0));
    float n110 = hash13(i + float3(1, 1, 0));
    float n001 = hash13(i + float3(0, 0, 1));
    float n101 = hash13(i + float3(1, 0, 1));
    float n011 = hash13(i + float3(0, 1, 1));
    float n111 = hash13(i + float3(1, 1, 1));
    return mix(mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
               mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}
static float noise2(float2 x) {
    float2 i = floor(x), f = fract(x);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash12(i), hash12(i + float2(1, 0)), f.x),
               mix(hash12(i + float2(0, 1)), hash12(i + float2(1, 1)), f.x), f.y);
}
static float fbm3(float3 p, int oct) {
    float a = 0.5, s = 0.0;
    for (int i = 0; i < oct; i++) { s += a * noise3(p); p = p * 2.03 + float3(1.7, 9.2, 3.1); a *= 0.5; }
    return s;
}
static float2 rot2(float2 p, float a) {
    float c = cos(a), s = sin(a);
    return float2(c * p.x - s * p.y, s * p.x + c * p.y);
}
static float3 pal(float h) {
    return 0.5 + 0.5 * cos(TAU * (h + float3(0.0, 0.33, 0.67)));
}
static float3 neon(float h) {
    float3 c = 0.5 + 0.5 * cos(TAU * (h + float3(0.0, 0.25, 0.60)));
    return c * c * (3.0 - 2.0 * c) + 0.05;
}
static float sat(float x) { return clamp(x, 0.0, 1.0); }

// ===========================================================================
// ACT 1 : IGNITION — riding the neon hyperwarp conduit
// ===========================================================================
static float sdBox2(float2 p, float2 b) {
    float2 d = abs(p) - b;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

static float3 act0(float2 p, float T, float local, float bf, float kick) {
    const float HW = 1.58, HH = 0.92, FR = 6.0, TH = 0.07, DEP = 0.20;
    float roll = 0.24 * sin(local * 0.65 + 0.3) + 0.08 * sin(local * 1.7);
    float2 pr = rot2(p, roll);
    float cx = 0.22 * sin(local * 0.85 + 0.2);
    float cy = 0.10 * sin(local * 1.2 + 1.3);
    float zc = 3.0 + 12.5 * local;
    float3 ro = float3(cx, cy, zc);
    float3 rd = normalize(float3(pr, 1.05));
    float3 glow = float3(0.0);
    float t = 0.0, hitT = 64.0, hitFr = 0.0, hitRz = 0.0;
    int mat = 0;
    float2 boxO = float2(HW, HH), boxI = float2(HW - DEP, HH - DEP);
    float3 wp = ro + rd * 64.0;
    for (int i = 0; i < 96; i++) {
        float3 pos = ro + rd * t;
        float2 q = pos.xy;
        float dw = min(HW - abs(q.x), HH - abs(q.y));
        float fr2 = max(sdBox2(q, boxO), -sdBox2(q, boxI));
        float rz = pos.z - FR * floor(pos.z / FR + 0.5);
        float fr = max(fr2, abs(rz) - TH);
        float d = min(dw, fr);
        float sl = max(d * 0.80, 0.004);
        if (fr < 1.0) {
            float rn = floor(pos.z / FR + 0.5);
            float h = fract(rn * 0.173 + 0.55) * 0.64 + 0.03;
            float3 rc = neon(h + 0.035 * sin(pos.x * 3.1 + pos.y * 4.2 + rn * 2.0));
            glow += rc * exp(-max(fr, 0.0) * 6.0) * sl * 0.34;
        }
        glow += float3(0.03, 0.10, 0.28) * exp(-max(dw, 0.0) * 5.0) * sl * 0.16;
        if (d < 0.0016 + t * 0.00045) {
            hitT = t; mat = (fr < dw) ? 1 : 2; hitFr = fr; hitRz = rz; wp = pos; break;
        }
        t += sl;
        if (t > 64.0) break;
    }
    float pulse = 0.82 + 0.42 * kick;
    float3 col = float3(0.01, 0.02, 0.06);
    float fog = exp(-hitT * 0.050);
    float3 glowSum = glow;
    if (mat == 1) {
        float rn = floor(wp.z / FR + 0.5);
        float ang = atan2(wp.y, wp.x);
        float h = fract(rn * 0.173 + 0.55) * 0.64 + 0.045;
        float3 c = neon(h + 0.05 * sin(ang * 3.0 + rn * 1.3));
        float seg = pow(0.5 + 0.5 * sin(ang * 7.0 + rn * 1.9 - T * 2.4), 5.0);
        float blocks = smoothstep(0.08, 0.22, abs(fract(ang * 2.2 + rn * 0.5 + 0.5) - 0.5));
        float cz = 1.0 - sat(abs(hitRz) / TH);
        float3 fc = c * ((0.28 + 0.75 * seg) * (0.45 + 0.55 * blocks)) + float3(0.9, 0.95, 1.0) * pow(cz, 6.0) * 0.9;
        col = fc * (1.55 + 0.85 * pulse) * fog + c * 0.12;
    } else if (mat == 2) {
        float ax = abs(wp.x), ay = abs(wp.y);
        float u, side;
        if (HW - ax < HH - ay) { u = wp.y; side = wp.x > 0.0 ? 0.0 : 1.0; }
        else { u = wp.x; side = wp.y > 0.0 ? 2.0 : 3.0; }
        float v = wp.z;
        float lineU = abs(fract(u * 2.2 + 0.5) - 0.5) / 2.2;
        float lineV = abs(fract(v / 1.5 + 0.5) - 0.5) * 1.5;
        float gU = 1.0 - smoothstep(0.0, 0.026, lineU);
        float gV = 1.0 - smoothstep(0.0, 0.030, lineV);
        float cell = floor(u * 2.2) + 9.0 * floor(v / 1.5) + side * 37.0;
        float rnd = hash12(float2(cell, 1.7));
        float wh = (side == 0.0) ? 0.56 : (side == 1.0) ? 0.46 : (side == 2.0) ? 0.01 : 0.15;
        float3 lc = neon(wh + 0.035 * sin(v * 0.15 + T * 0.8 + side * 1.4));
        float runner = pow(0.5 + 0.5 * sin(v * 2.0 - T * 9.0 + u * 4.0 + side * 2.0), 7.0);
        float3 base = float3(0.016, 0.022, 0.050) * (0.55 + 0.8 * rnd);
        base += float3(0.006, 0.012, 0.030) * smoothstep(0.0, 0.45, lineU + lineV);
        base *= 0.65 + 0.35 * smoothstep(-HH, HH, u) * smoothstep(HH, -HH, u) * 0.0 + 0.15;
        // In-panel light bars: a handful of cells hold bright vertical tubes.
        float cu = fract(u * 2.2), cv = fract(v / 1.5 + 0.27);
        float rnd2 = hash12(float2(cell * 1.37 + 3.1, side + 9.0));
        float bar = (1.0 - smoothstep(0.0, 0.055, abs(cu - 0.5 + 0.12 * (rnd2 - 0.5))))
                  * smoothstep(0.18, 0.26, cv) * (1.0 - smoothstep(0.72, 0.82, cv));
        float lit = step(0.70, rnd2);
        float3 barC = neon(wh + 0.16 + 0.10 * rnd2);
        float3 lines = lc * ((gU + gV) * (0.50 + 1.9 * runner) + 0.8 * runner * gU * gV) * pulse;
        lines += barC * bar * lit * (0.85 + 0.55 * sin(T * 5.0 + rnd2 * 40.0) * 0.5 + 0.75 * runner) * pulse * 1.35;
        // Central rail light.
        float rail = 1.0 - smoothstep(0.0, 0.024, abs(u));
        lines += lc * rail * (0.55 + 1.4 * pow(0.5 + 0.5 * sin(v * 1.2 - T * 6.0 + side), 4.0)) * pulse;
        lines += float3(0.8, 0.9, 1.0) * pow(rail, 4.0) * 0.45 * pulse;
        float3 shade = base + lines;
        float3 fogc = float3(0.022, 0.06, 0.17) * (0.7 + 0.5 * kick);
        col = mix(fogc, shade, fog);
    } else {
        col = float3(0.008, 0.02, 0.07);
    }
    col += glowSum * (0.65 + 0.25 * fog) * 0.82;
    float r = length(p);
    float core = 1.15 * exp(-r * 5.5) + 2.6 * exp(-r * 19.0);
    float3 coreC = mix(float3(0.2, 0.5, 1.0), float3(1.0, 0.93, 0.82), exp(-r * 10.0));
    col += coreC * core * (0.62 + 0.45 * kick);
    col += float3(0.22, 0.45, 1.0) * (0.5 * exp(-abs(p.y) * 42.0) * exp(-abs(p.x) * 2.8)) * (0.6 + 0.4 * kick);
    return col;
}

// ===========================================================================
// ACT 2 : EVENT HORIZON — Schwarzschild geodesics, accretion disk, lensed sky
// ===========================================================================
static float3 starLayer(float3 d, float sc, float seed, float T) {
    float3 q = d * sc;
    float3 c = floor(q), f = q - c;
    float h = hash13(c + seed);
    float3 off = float3(hash13(c + seed + 1.37), hash13(c + seed + 2.71), hash13(c + seed + 4.13));
    float dist = length(f - off);
    float star = pow(max(0.0, 1.0 - dist * 7.5), 6.0);
    float tw = 0.72 + 0.28 * sin(T * 3.0 + h * 90.0);
    float3 tint = mix(float3(0.62, 0.78, 1.0), float3(1.0, 0.86, 0.68), fract(h * 7.3));
    return tint * star * tw * (0.35 + 2.6 * h * h);
}
static float3 backdrop(float3 d, float T) {
    float3 col = float3(0.004, 0.006, 0.016);
    float band = exp(-pow(abs(dot(d, normalize(float3(0.35, 0.72, 0.5)))), 2.0) * 16.0);
    float neb = fbm3(d * 2.6 + float3(4.0, 1.0, 7.0), 4);
    float neb2 = fbm3(d * 5.0 + float3(1.0, 8.0, 2.0), 3);
    col += band * mix(float3(0.09, 0.08, 0.30), float3(0.5, 0.16, 0.42), smoothstep(0.3, 0.7, neb)) * (0.38 + 1.25 * neb);
    col += float3(0.04, 0.09, 0.21) * smoothstep(0.4, 0.75, neb2) * neb2 * 1.7;
    col += 1.45 * (starLayer(d, 42.0, 0.0, T) + starLayer(d, 74.0, 11.0, T) + starLayer(d, 121.0, 23.0, T));
    return col;
}
static float3 diskColor(float3 pc, float3 ro, float T, float kick) {
    float r = length(pc.xz);
    float phi = atan2(pc.z, pc.x);
    float ang = phi - (2.4 * T) / (r * sqrt(r));
    float ca = cos(ang), sa = sin(ang);
    float n1 = noise3(float3(ca * 1.7, sa * 1.7, r * 0.9) + float3(3.0, 1.0, 2.0));
    float n2 = noise3(float3(ca * 3.8, sa * 3.8, r * 2.3) + float3(7.0, 2.0, 1.0));
    float n3 = noise3(float3(ca * 8.0, sa * 8.0, r * 5.2) + float3(1.0, 5.0, 3.0));
    float n = sat((0.46 * n1 + 0.33 * n2 + 0.21 * n3 - 0.22) * 1.9);
    float spiral = 0.5 + 0.5 * sin(2.0 * ang + 3.8 * log(r) + 1.2 * n1 * 3.0);
    float tR = sat((r - 2.3) / 7.9);
    float dens = smoothstep(2.22, 2.65, r) * (1.0 - smoothstep(7.0, 10.2, r));
    float heat = sat(n * 1.25 + 0.25 * spiral);
    float3 warm = mix(float3(1.0, 0.78, 0.42), float3(1.0, 0.32, 0.045), smoothstep(0.0, 0.55, tR));
    warm = mix(warm, float3(0.44, 0.045, 0.012), smoothstep(0.45, 1.0, tR));
    float3 c = mix(warm * (0.38 + 0.40 * n1), float3(1.0, 0.88, 0.68), pow(heat, 3.0) * 0.72);
    c = mix(c, float3(0.62, 0.84, 1.0), exp(-pow((r - 2.4) * 1.9, 2.0)) * 0.48);
    float gaps = 0.72 + 0.28 * sin(r * 4.7 + n1 * 9.0);
    float bright = dens * (0.12 + 1.1 * n * (0.55 + 0.45 * spiral) + 0.3 * spiral * spiral) * gaps;
    bright *= 1.0 + 0.35 * exp(-(r - 2.3) * 1.5);
    float3 vdir = float3(-pc.z, 0.0, pc.x) / max(r, 1e-3);
    float3 toCam = normalize(ro - pc);
    float dop = dot(vdir, toCam);
    float beam = pow(clamp(1.0 + 0.55 * dop, 0.05, 2.2), 3.0);
    c = mix(c, c * float3(0.58, 0.82, 1.26), sat(dop) * 0.88);
    c = mix(c, c * float3(1.12, 0.58, 0.36), sat(-dop) * 0.8);
    return c * bright * beam * (1.15 + 0.3 * kick) * 1.75;
}
static float3 act1(float2 p, float T, float local, float bf, float kick) {
    float az = 0.62 + local * 0.085;
    float R = 12.4 + 0.7 * sin(local * 0.36 + 0.4);
    float ch = 1.42 + 0.42 * sin(local * 0.31 + 0.8);
    float sh = 0.025 * exp(-local * 2.5);
    float3 ro = float3(R * cos(az), ch + sh * sin(local * 31.0), R * sin(az));
    float3 ta = float3(0.0, -0.05 + sh * sin(local * 27.0), 0.0);
    float3 ww = normalize(ta - ro);
    float3 uu = normalize(cross(ww, float3(0.0, 1.0, 0.0)));
    float3 vv = cross(uu, ww);
    float3 v = normalize(p.x * uu + p.y * vv + ww * 1.35);
    float3 pos = ro;
    float h2 = dot(cross(pos, v), cross(pos, v));
    float3 haze = float3(0.0), disk = float3(0.0);
    int state = 0; // 0 = exhausted (black), 2 = escaped, 3 = disk
    for (int i = 0; i < 104; i++) {
        float r2 = dot(pos, pos);
        if (r2 < 1.0) { state = 0; break; }
        if (r2 > 460.0 && dot(pos, v) > 0.0) { state = 2; break; }
        float r = sqrt(r2);
        float dt = clamp(0.068 * r, 0.034, 0.42);
        float3 a1 = -1.5 * h2 * pos / (r2 * r2 * r);
        float3 pn = pos + v * dt + 0.5 * a1 * dt * dt;
        float rn2 = dot(pn, pn);
        float rn = sqrt(rn2);
        float3 a2 = -1.5 * h2 * pn / (rn2 * rn2 * rn);
        float3 vn = v + 0.5 * (a1 + a2) * dt;
        if (r > 2.0 && r < 11.5) {
            float hz = exp(-abs(pos.y) * 5.5) * sat(1.0 - abs(r - 4.7) / 5.5) * dt;
            haze += float3(1.0, 0.4, 0.14) * hz * 0.05 * (0.8 + 0.35 * kick);
        }
        if (pos.y * pn.y < 0.0) {
            float f = pos.y / (pos.y - pn.y);
            float3 pc = mix(pos, pn, f);
            float rr = length(pc.xz);
            if (rr > 2.3 && rr < 10.2) {
                disk += diskColor(pc, ro, T, kick);
                state = 3;
                break;
            }
        }
        pos = pn; v = vn;
    }
    float3 col = haze;
    if (state == 3) {
        col += disk;
    } else if (state == 2) {
        col += backdrop(normalize(v), T) * (0.92 + 0.08 * sin(kick * 4.0));
    } else {
        col *= 0.12;
    }
    // subtle photographic bloom from the disk (not over the shadow core).
    float3 dc = float3(1.0, 0.42, 0.16);
    float halo = exp(-length(p * float2(0.72, 1.0)) * 2.6);
    col += dc * 0.12 * halo * sat(length(p) - 0.06) * (0.7 + 0.3 * kick) * float(state == 0 ? 1.0 : 1.0);
    return col;
}

// ===========================================================================
// ACT 3 : HYPERFRACTAL — a living Mandelbulb, raymarched at up to 8.5th power
// ===========================================================================
static float bulbDE(float3 c, float P, thread float &trap) {
    float3 z = c;
    float dr = 1.0, r = 0.0, tr = 1e5;
    for (int i = 0; i < 6; i++) {
        r = length(z);
        if (r > 2.0) break;
        float rr = max(r, 1e-5);
        float theta = acos(clamp(z.z / rr, -1.0, 1.0)) * P;
        float phi = atan2(z.y, z.x) * P;
        float rp = pow(rr, P - 1.0);
        float zr = rp * rr;
        dr = dr * P * rp + 1.0;
        float st = sin(theta), ct = cos(theta);
        z = zr * float3(st * cos(phi), st * sin(phi), ct) + c;
        tr = min(tr, abs(z.z) + 0.35 * abs(z.x));
        if (dot(z, z) > 4.0) break;
    }
    r = length(z);
    trap = tr;
    return 0.5 * log(max(r, 1e-6)) * r / max(dr, 1e-6);
}
static float3 act2(float2 p, float T, float local, float bf, float kick) {
    float P = 7.6 + 0.9 * sin(local * 0.5 + 0.4);
    float az = 0.55 + local * 0.135;
    float el = 0.28 + 0.34 * sin(local * 0.3 + 0.7);
    float rad = 3.0 + 0.30 * sin(local * 0.41 + 0.2);
    float3 ro = rad * float3(cos(az) * cos(el), sin(el), sin(az) * cos(el));
    float3 ta = float3(0.0, 0.0, 0.0);
    float3 ww = normalize(ta - ro);
    float3 uu = normalize(cross(ww, float3(0.0, 1.0, 0.0)));
    float3 vv = cross(uu, ww);
    float3 rd = normalize(p.x * uu + p.y * vv + ww * 2.32);
    // bounding sphere
    const float BR = 1.42;
    float b = dot(ro, rd), c = dot(ro, ro) - BR * BR;
    float h = b * b - c;
    float3 col = float3(0.0);
    float aura = 0.0, hitMask = 0.0;
    if (h > 0.0) {
        float sq = sqrt(h);
        float t = max(-b - sq, 0.0), t1 = -b + sq;
        float hitT = -1.0, trap = 0.0;
        for (int i = 0; i < 70; i++) {
            float3 q = ro + rd * t;
            float tr;
            float d = bulbDE(q, P, tr);
            aura = max(aura, exp(-d * 17.0));
            if (d < 0.00040 * (1.0 + t * 0.45)) { hitT = t; trap = tr; break; }
            t += d * 0.90;
            if (t > t1) break;
        }
        if (hitT > 0.0) {
            hitMask = 1.0;
            float3 pos = ro + rd * hitT;
            const float e = 0.0011;
            float3 k1 = float3(1.0, -1.0, -1.0), k2 = float3(-1.0, -1.0, 1.0),
                   k3 = float3(-1.0, 1.0, -1.0), k4 = float3(1.0, 1.0, 1.0);
            float dum;
            float d1 = bulbDE(pos + k1 * e, P, dum), d2 = bulbDE(pos + k2 * e, P, dum),
                  d3 = bulbDE(pos + k3 * e, P, dum), d4 = bulbDE(pos + k4 * e, P, dum);
            float3 n = normalize(k1 * d1 + k2 * d2 + k3 * d3 + k4 * d4);
            float ao = clamp(bulbDE(pos + n * 0.055, P, dum) / 0.055, 0.0, 1.0);
            float3 L1 = normalize(uu * 0.62 + vv * 0.55 - ww * 0.56);
            float3 L2 = normalize(uu * -0.72 - vv * 0.18 - ww * 0.25 + vv * 0.1);
            float df1 = sat(dot(n, L1) * 0.5 + 0.5);
            float df2 = sat(dot(n, L2) * 0.5 + 0.5);
            float3 H1 = normalize(L1 - rd);
            float spec = pow(sat(dot(n, H1)), 42.0);
            float fres = pow(1.0 - sat(dot(n, -rd)), 3.0);
            float k = sat(0.5 + 0.36 * pos.y + 0.24 * n.x + 0.24 * sin(2.8 * pos.x + 2.2 * pos.z + 0.45 * local)
                        + 0.16 * sin(trap * 3.1 - 0.6 * local));
            float3 c1 = float3(0.05, 0.22, 0.95);
            float3 c2 = float3(0.95, 0.08, 0.58);
            float3 c3 = float3(1.0, 0.68, 0.14);
            float3 alb = (k < 0.36) ? mix(c1, c2, smoothstep(0.0, 0.36, k))
                       : (k < 0.70) ? mix(c2, c3, smoothstep(0.36, 0.70, k))
                       : mix(c3, float3(1.0, 0.94, 0.72), smoothstep(0.70, 1.0, k));
            alb = 0.08 + 0.92 * alb;
            float3 keyC = float3(1.0, 0.86, 0.68);
            float3 fillC = float3(0.14, 0.38, 1.0) * (1.0 + 0.3 * sin(local * 0.5));
            float3 rimC = mix(float3(0.12, 0.48, 1.0), float3(1.0, 0.74, 0.32), k);
            float3 shade = alb * (0.06 + 1.45 * df1 * df1 * keyC + 0.28 * df2 * fillC) * (0.28 + 0.72 * ao);
            shade += float3(1.0, 0.92, 0.8) * spec * 2.8 * (0.35 + 0.65 * ao);
            shade += rimC * fres * (0.16 + 0.08 * kick);
            shade += alb * alb * 0.35 * ao * ao;
            float vein = pow(0.5 + 0.5 * sin(trap * 9.0 + local * 0.7), 10.0);
            shade += mix(float3(0.2, 0.7, 1.0), float3(1.0, 0.7, 0.3), k) * vein * 0.22 * ao;
            // depth fade into the cosmic backdrop
            float fog = exp(-hitT * 0.11);
            col = mix(float3(0.015, 0.02, 0.055), shade * (1.28 + 0.35 * kick), fog);
        } else {
            col = backdrop(normalize(rd), T) * 0.62 + float3(0.008, 0.012, 0.035);
        }
    } else {
        col = backdrop(normalize(rd), T) * 0.62 + float3(0.008, 0.012, 0.035);
    }
    if (hitMask < 0.5) {
        float3 hc = mix(float3(0.10, 0.38, 1.0), float3(0.85, 0.2, 0.95), 0.5 + 0.5 * sin(local * 0.35 + 0.6));
        col += hc * aura * aura * (0.48 + 0.28 * kick) * 1.05;
        // soft nebula glow behind the object
        col += float3(0.07, 0.035, 0.22) * exp(-length(p * float2(0.8, 1.0)) * 2.0) * 0.65;
    }
    return col;
}

// ===========================================================================
// ACT 4 : SUPERNOVA — a procedural spiral galaxy gives birth to a shockwave
// ===========================================================================
static float3 act3(float2 p, float T, float local, float bf, float kick) {
    float az = 0.75 + local * 0.07;
    float el = 0.67 + 0.10 * sin(local * 0.30 + 0.4);
    float dist = 22.0 - 1.2 * sin(local * 0.24 + 0.3) - 1.6 * smoothstep(9.0, 13.0, local);
    float3 ro = dist * float3(cos(az) * cos(el), sin(el), sin(az) * cos(el));
    float3 ww = normalize(-ro);
    float3 uu = normalize(cross(ww, float3(0.0, 1.0, 0.0)));
    float3 vv = cross(uu, ww);
    float3 rd = normalize(p.x * uu + p.y * vv + ww * 2.0);
    float3 sky = backdrop(rd, T) * 0.58 + float3(0.004, 0.007, 0.018);
    float3 col = sky;
    float rp = length(p);
    float swT = local - 9.6;
    float rw = swT > 0.0 ? 1.5 + swT * 2.65 : -20.0;
    float boom = smoothstep(9.2, 13.5, local);
    if (rd.y < -0.0005) {
        float tt = -ro.y / rd.y;
        float3 hp = ro + rd * tt;
        float r = length(hp.xz);
        if (r < 16.0) {
            float phi = atan2(hp.z, hp.x);
            float rn = max(r, 0.32);
            float lr = log(rn);
            float armArg = 2.0 * phi - 3.3 * lr + 0.40 * local + 0.9;
            float arm = 0.5 + 0.5 * cos(armArg);
            float armD = pow(arm, 5.0);
            float dust = pow(0.5 + 0.5 * cos(armArg - 0.74 + 0.2 * sin(r * 3.6)), 2.5);
            float sang = phi - 1.35 * local / (0.9 + 0.38 * r);
            float ca = cos(sang), sa = sin(sang);
            float n1 = noise3(float3(ca * 2.0, sa * 2.0, r * 0.8) + float3(1.0, 3.0, 5.0));
            float n2 = noise3(float3(ca * 4.8, sa * 4.8, r * 2.0) + float3(4.0, 1.0, 2.0));
            float n3 = noise3(float3(ca * 11.0, sa * 11.0, r * 4.7) + float3(8.0, 4.0, 1.0));
            float n = sat((0.46 * n1 + 0.33 * n2 + 0.21 * n3 - 0.2) * 1.9);
            float fade = 1.0 - smoothstep(10.0, 14.8, r);
            float bulge = exp(-r * r / 1.7);
            float tR = sat(r / 12.5);
            float3 colA = mix(float3(1.0, 0.62, 0.20), float3(1.0, 0.22, 0.45), smoothstep(0.06, 0.30, tR));
            colA = mix(colA, float3(0.10, 0.42, 1.0), smoothstep(0.26, 0.60, tR));
            colA = mix(colA, float3(0.42, 0.16, 0.95), smoothstep(0.62, 0.95, tR));
            colA = mix(colA, float3(0.80, 0.93, 1.0), pow(n, 2.5) * 0.55);
            float clump = smoothstep(0.26, 0.78, n2);
            float arms = armD * (0.30 + 1.55 * n) * (0.42 + 0.9 * clump) * 2.5;
            float diffuse = (0.06 + 0.26 * n + 0.10 * n2) * exp(-r * 0.30) * 0.8;
            float dustLane = dust * (0.45 + 0.55 * n2);
            float den = (arms + diffuse) * fade;
            float3 g = colA * den * (1.0 - 0.82 * dustLane);
            g += float3(1.0, 0.80, 0.50) * bulge * (2.6 + 1.0 * kick) * fade;
            g += float3(0.92, 0.95, 1.0) * exp(-r * r / 0.16) * 4.2 * fade;
            // hot pink star-forming knots + blue clusters
            float knot = smoothstep(0.70, 0.90, n3) * smoothstep(0.15, 0.60, arm);
            g += float3(1.0, 0.15, 0.42) * knot * (0.6 + 1.2 * n) * fade * 1.05;
            float blueK = smoothstep(0.60, 0.85, n2) * armD;
            g += float3(0.50, 0.78, 1.0) * blueK * 1.2 * fade * (0.6 + 0.5 * sin(local * 2.0 + r * 4.0));
            // sparkling young stars in the disk
            float2 sc = hp.xz * 3.0;
            float2 ci = floor(sc), cf = fract(sc) - 0.5;
            float h = hash12(ci + 3.7);
            float2 so = float2(hash12(ci + 1.3), hash12(ci + 2.9)) - 0.5;
            float star = pow(max(0.0, 1.0 - length(cf - so * 0.72) * 10.0), 7.0);
            float3 stc = mix(float3(0.72, 0.88, 1.0), float3(1.0, 0.82, 0.6), fract(h * 5.3));
            g += stc * star * step(0.62, h) * (0.45 + 2.3 * armD) * fade * (2.0 + 0.6 * kick);
            // supernova shockwave tearing through the disk
            if (swT > 0.0) {
                float dr = r - rw;
                float ring = exp(-dr * dr * 10.0);
                float ripple = (0.5 + 0.5 * cos(dr * 3.6 + 1.2 * n2)) * exp(-abs(dr) * 1.05);
                float ins = smoothstep(rw + 0.18, rw - 0.45, r);
                g *= 1.0 + 0.38 * ins;
                float3 swc = mix(float3(0.35, 0.74, 1.0), float3(0.88, 0.35, 1.0), sat(-dr * 0.6));
                g += swc * ring * (3.3 * (0.65 + 0.55 * n2));
                g += float3(0.38, 0.70, 1.0) * ripple * 0.62 * sat(1.0 - abs(dr) / 7.5);
                g += float3(0.24, 0.38, 1.0) * ins * 0.20 * (arms + diffuse) * (1.0 + 0.5 * n);
            }
            col = mix(sky, g, fade);
        }
    }
    // stellar halo + building glare around the nucleus
    float halo = exp(-rp * 3.3) * (0.22 + 0.30 * boom) + 0.38 * exp(-rp * 9.0);
    col += float3(0.95, 0.50, 0.28) * halo * (0.30 + 0.22 * kick + 0.44 * boom);
    col += float3(0.22, 0.38, 1.0) * exp(-rp * 2.0) * 0.085 * boom;
    // the burst: energy swells and whites out into the loop point
    float bl = smoothstep(11.8, 15.36, local);
    col += float3(0.70, 0.86, 1.0) * (pow(bl, 3.0) * 1.1 + pow(bl, 9.0) * 9.0);
    return col;
}

// ===========================================================================
// Main
// ===========================================================================
fragment float4 fs(VOut in [[stage_in]], constant U &u [[buffer(0)]]) {
    float2 res = u.res;
    float2 uv = in.uv;
    float T = u.t;
    float beats = T * (125.0 / 60.0);
    float actf = floor(beats / 32.0);
    int act = int(actf);
    if (act > 3) act = 3;
    float local = (beats - actf * 32.0) * 0.48;
    float bf = fract(beats);
    float kick = exp(-bf * 5.5);
    float2 p = (uv * 2.0 - 1.0) * float2(res.x / res.y, 1.0) * (1.0 - 0.013 * kick);

    float3 col;
    if (act == 0) col = act0(p, T, local, bf, kick);
    else if (act == 1) col = act1(p, T, local, bf, kick);
    else if (act == 2) col = act2(p, T, local, bf, kick);
    else col = act3(p, T, local, bf, kick);

    if (act == 2) col *= 1.12;
    // impact flash on every act boundary
    col += float3(0.65, 0.85, 1.0) * 1.35 * exp(-local * 11.0);
    // vignette
    float2 q = uv - 0.5;
    col *= 1.0 - 1.25 * dot(q, q);
    // filmic-ish tone map
    col = 1.0 - exp(-col * 1.15);
    // saturation + contrast
    float luma = dot(col, float3(0.299, 0.587, 0.114));
    col = mix(float3(luma), col, 1.15);
    col = pow(max(col, 0.0), float3(0.92));
    // fine grain
    float g = hash12(uv * res + fract(T * 5.0) * 117.0) - 0.5;
    col += g * 0.022;
    return float4(clamp(col, 0.0, 1.0), 1.0);
}
