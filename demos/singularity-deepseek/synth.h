// Procedural soundtrack for SINGULARITY. 125 BPM, A minor, 32 bars, 48 kHz stereo.
// Everything is synthesised from scratch: no samples, no tables.
#ifndef SYNTH_H
#define SYNTH_H

#include <math.h>
#include <stdint.h>

#define SYN_SR      48000
#define SYN_BEAT    23040            // 60/125 s
#define SYN_STEP    5760             // 16th note
#define SYN_BAR     92160            // 4 beats (1.92 s)
#define SYN_ACT     (SYN_BAR * 8)    // 15.36 s
#define SYN_LOOP    (SYN_ACT * 4)    // 61.44 s

#define DELAY_LEN   17280            // dotted 8th
#define DELAY_BUF   32768

static uint64_t sy_pos;
static uint64_t sy_lp;
static uint32_t sy_rng[2];
static float sy_bass_lp, sy_pad_lpa, sy_pad_lpb, sy_pad_rpa, sy_pad_rpb;
static float sy_arp_lpL, sy_arp_lpR, sy_lead_lp;
static float sy_prev_nL, sy_prev_nR, sy_bandL, sy_bandR;
static float sy_delayL[DELAY_BUF], sy_delayR[DELAY_BUF];
static float sy_lead_env, sy_lead_f, sy_lead_p1, sy_lead_p2, sy_lead_p3, sy_lead_age;
static int   sy_lead_on;
static int   sy_last_step;

static void synth_init(void) {
    sy_rng[0] = 0x13579bdfu; sy_rng[1] = 0x2468ace1u;
    sy_last_step = -1;
}

// Chord tables (MIDI notes). A minor: Am - F - C - G, one chord per bar.
static const unsigned char sy_pad_notes[4][4] = {
    { 57, 60, 64, 69 },   // Am
    { 53, 57, 60, 65 },   // F
    { 60, 64, 67, 72 },   // C
    { 55, 59, 62, 67 }    // G
};
static const unsigned char sy_arp_notes[4][6] = {
    { 69, 72, 76, 81, 84, 88 },   // Am: A4 C5 E5 A5 C6 E6
    { 65, 69, 72, 77, 81, 84 },   // F : F4 A4 C5 F5 A5 C6
    { 72, 76, 79, 84, 88, 91 },   // C : C5 E5 G5 C6 E6 G6
    { 67, 71, 74, 79, 83, 86 }    // G : G4 B4 D5 G5 B5 D6
};
static const unsigned char sy_bass_root[4] = { 45, 41, 48, 43 }; // A2 F2 C3 G2
static const unsigned char sy_arp_pat[16] = { 0, 2, 1, 3, 2, 4, 3, 5, 4, 2, 3, 1, 2, 0, 2, 3 };
static const signed char sy_bass_pat[2][16] = {
    { -1, -1, 0, -1, -1, -1, 0, 12, -1, -1, 0, -1, -1, -1, 0, 12 },  // acts 1-2 (0-based)
    { -1, -1, 0, 12, -1, -1, 0, 12, -1, -1, 0, 12, -1, -1, 0, 12 }   // acts 3-4 (0-based)
};
static const unsigned char sy_lead_notes[4][16] = {
    { 76, 76, 76, 76, 76, 76, 74, 74, 72, 72, 72, 72, 71, 71, 71, 71 }, // Am
    { 72, 72, 72, 72, 72, 72, 69, 69, 69, 69, 72, 72, 74, 74, 72, 72 }, // F
    { 76, 76, 76, 76, 76, 76, 79, 79, 76, 76, 76, 76, 72, 72, 72, 72 }, // C
    { 74, 74, 74, 74, 74, 74, 71, 71, 67, 67, 67, 67, 71, 71, 74, 74 }  // G
};

static inline float sy_midi(float m) { return 440.0f * exp2f((m - 69.0f) / 12.0f); }

// Band-limited sawtooth (polyBLEP). ph in [0,1), dt = freq / SR.
static inline float sy_saw(float ph, float dt) {
    float v = 2.0f * ph - 1.0f;
    if (ph < dt) {
        float t = ph / dt;
        v -= t + t - t * t - 1.0f;
    } else if (ph > 1.0f - dt) {
        float t = (ph - 1.0f) / dt;
        v -= t * t + t + t + 1.0f;
    }
    return v;
}

static inline float sy_noise(uint32_t *s) {
    uint32_t x = *s;
    x ^= x << 13; x ^= x >> 17; x ^= x << 5;
    *s = x;
    return (float)(int32_t)x * (1.0f / 2147483648.0f);
}

// Render the next `frames` interleaved stereo frames into out[]. Thread-affine:
// called from a single CoreAudio render thread. Advances sy_pos continuously.
static void synth_render(float *out, int frames) {
    for (int i = 0; i < frames; i++) {
        uint64_t lp = sy_lp;
        int stepAbs = (int)(lp / SYN_STEP);
        int step = stepAbs & 15;
        int barAbs = stepAbs >> 4;
        int act = barAbs >> 3;
        int chord = barAbs & 3;
        int barInAct = barAbs & 7;
        int stepPos = (int)(lp - (uint64_t)stepAbs * SYN_STEP);
        int beatPos = stepPos + (step & 3) * SYN_STEP;
        int beatIdx = step >> 2;
        float st = (float)stepPos / SYN_SR;
        float fb = (float)beatPos / SYN_SR;
        float barT = (float)((int)(lp % SYN_BAR)) / SYN_SR;
        uint64_t inAct = lp % SYN_ACT;
        float actT = (float)inAct / SYN_SR;

        // New 16th: update the monosynth lead gate/frequency.
        if (stepAbs != sy_last_step) {
            sy_last_step = stepAbs;
            int note = (act >= 2) ? sy_lead_notes[chord][step] : 0;
            if (note) {
                float nf = sy_midi((float)note);
                if (nf != sy_lead_f) sy_lead_age = 0.0f;
                sy_lead_f = nf;
                sy_lead_on = 1;
            } else {
                sy_lead_on = 0;
            }
        }

        // Sidechain: strongest at the kick, relaxing across the beat.
        float side = expf(-fb * 6.4f);

        // ---- Kick drum ---------------------------------------------------
        float kphase = 6.2831853f * (44.0f * fb + 125.0f * (1.0f - expf(-fb * 32.0f)) / 32.0f);
        float kick = sinf(kphase) * expf(-fb * 7.2f);
        kick = tanhf(kick * 1.8f) * 0.82f;

        // ---- Noise generators (hats, snare, riser, crash) ----------------
        float nl = sy_noise(&sy_rng[0]);
        float nr = sy_noise(&sy_rng[1]);
        float hl = nl - sy_prev_nL; sy_prev_nL = nl;
        float hr = nr - sy_prev_nR; sy_prev_nR = nr;
        sy_bandL += 0.35f * (hl - sy_bandL);
        sy_bandR += 0.35f * (hr - sy_bandR);

        float hatEnv = 0.0f;
        if ((step & 3) == 2) hatEnv += expf(-st * 21.0f) * (act >= 1 ? 0.55f : 0.38f);
        if (act >= 1) hatEnv += expf(-st * 88.0f) * ((step & 1) ? 0.16f : 0.27f);
        if (act == 0 && barAbs >= 2) hatEnv += expf(-st * 88.0f) * 0.16f;
        if (act == 0 && barAbs < 2) hatEnv *= 0.0f;
        float hat = 0.145f * hatEnv;

        // Clap/snare on beats 2 and 4 (including a little pitched body).
        float clapL = 0.0f, clapR = 0.0f;
        float clapEnable = (act > 0 || barAbs >= 4) ? 1.0f : 0.0f;
        if (beatIdx == 1 || beatIdx == 3) {
            float ce = expf(-fb * 21.0f) * (0.72f + 0.28f * cosf(fb * 6.2831853f * 72.0f));
            float body = sinf(6.2831853f * 185.0f * fb) * expf(-fb * 34.0f);
            float na = clapEnable * ce * 0.24f;
            float ba = clapEnable * body * 0.12f;
            clapL = (0.62f * hl + 0.38f * sy_bandL) * na + ba;
            clapR = (0.62f * hr + 0.38f * sy_bandR) * na + ba;
        }

        // Snare roll + noise riser into each act change; crash on the downbeat.
        float roll = 0.0f, riser = 0.0f, crash = 0.0f;
        if (barInAct == 7 && beatIdx >= 2) {
            float vel = 0.45f + 0.55f * (float)(step - 8) / 7.0f;
            roll = expf(-st * 52.0f) * vel * 0.17f * clapEnable;
        }
        if (inAct > SYN_ACT - 2 * SYN_BEAT) {
            float u = (float)(inAct - (SYN_ACT - 2 * SYN_BEAT)) / (float)(2 * SYN_BEAT);
            riser = u * u * 0.15f;
        }
        crash = expf(-actT * 2.6f) * 0.14f;
        // Supernova accent: bar 5 of the last act (9.6 s in) gets a sub drop + cymbal wash.
        float novaN = 0.0f, novaB = 0.0f;
        if (act == 3 && inAct >= 5 * (uint64_t)SYN_BAR) {
            float nt = (float)(inAct - 5 * (uint64_t)SYN_BAR) / SYN_SR;
            novaN = expf(-nt * 2.2f) * 0.22f;
            novaB = sinf(6.2831853f * (42.0f * nt + 90.0f * (1.0f - expf(-nt * 18.0f)) / 18.0f))
                    * expf(-nt * 2.3f) * 0.30f;
        }
        float percL = hl * (hat + riser + crash + roll + novaN) + clapL;
        float percR = hr * (hat + riser + crash + roll + novaN) + clapR;

        // ---- Bass ---------------------------------------------------------
        int boff = sy_bass_pat[act >= 2 ? 1 : 0][step];
        float bass = 0.0f;
        if (boff >= 0) {
            float bfreq = sy_midi((float)(sy_bass_root[chord] + boff));
            float bdt = bfreq / SYN_SR;
            float bph = fmodf(bfreq * st, 1.0f);
            float saw = sy_saw(bph, bdt);
            float sub = sinf(6.2831853f * 0.5f * bfreq * st);
            float be = expf(-st * 18.0f) * (1.0f - expf(-st * 500.0f));
            be *= 1.0f - fminf(fmaxf((st - 0.106f) / 0.014f, 0.0f), 1.0f) * 0.5f;
            float bx = 0.70f * saw + 0.65f * sub;
            float cut = 240.0f + 520.0f * (0.5f + 0.5f * sinf(barT * 9.0f + (float)act)) + (act >= 2 ? 360.0f : 0.0f);
            float fc = 1.0f - expf(-6.2831853f * cut / SYN_SR);
            sy_bass_lp += (bx - sy_bass_lp) * fc;
            bass = tanhf(sy_bass_lp * 2.4f) * be * 0.47f;
        }
        bass *= (0.25f + 0.75f * (1.0f - side));
        float bassMix = bass;

        // ---- Pad ----------------------------------------------------------
        float penv = fminf(barT * 25.0f, 1.0f) * fminf((1.92f - barT) * 14.0f, 1.0f);
        float padv = 0.0f;
        float padL = 0.0f, padR = 0.0f;
        if (penv > 0.0f) {
            float cut = 360.0f + 2900.0f * fminf((float)barAbs / 6.0f, 1.0f) + 350.0f * sinf((float)lp / SYN_SR * 0.7f) + (act >= 2 ? 500.0f : 0.0f);
            float fc = 1.0f - expf(-6.2831853f * cut / SYN_SR);
            for (int n = 0; n < 4; n++) {
                float f = sy_midi((float)sy_pad_notes[chord][n]);
                float f1 = f * 1.0032f, f2 = f * 0.9968f;
                float s1 = sy_saw(fmodf(f1 * barT, 1.0f), f1 / SYN_SR);
                float s2 = sy_saw(fmodf(f2 * barT + 0.37f, 1.0f), f2 / SYN_SR);
                padL += s1 * 0.62f + s2 * 0.38f;
                padR += s1 * 0.38f + s2 * 0.62f;
            }
            padL *= 0.115f;
            padR *= 0.115f;
            sy_pad_lpa += (padL - sy_pad_lpa) * fc;
            sy_pad_lpb += (sy_pad_lpa - sy_pad_lpb) * fc * 0.8f;
            sy_pad_rpa += (padR - sy_pad_rpa) * fc;
            sy_pad_rpb += (sy_pad_rpa - sy_pad_rpb) * fc * 0.8f;
            padv = penv * (0.30f + 0.70f * (1.0f - side));
            padL = sy_pad_lpb * padv * 2.6f;
            padR = sy_pad_rpb * padv * 2.6f;
        } else {
            padL = 0.0f;
            padR = 0.0f;
        }
        // Soft intro fade for the pad so the opening bar breathes in.
        if (act == 0) {
            float fi = fminf((float)barAbs / 1.5f, 1.0f);
            padL *= fi; padR *= fi;
        }

        // ---- Arpeggiator / pluck -----------------------------------------
        float arpL = 0.0f, arpR = 0.0f;
        float arpVol = (act == 0) ? fminf(fmaxf(((float)barAbs - 1.5f) / 2.5f, 0.0f), 1.0f) : 1.0f;
        {
            float f = sy_midi((float)sy_arp_notes[chord][sy_arp_pat[step]]);
            float f1 = f * 1.004f, f2 = f * 0.996f;
            float s1 = sy_saw(fmodf(f1 * st, 1.0f), f1 / SYN_SR);
            float s2 = sy_saw(fmodf(f2 * st, 1.0f), f2 / SYN_SR);
            float ae = expf(-st * 17.0f) * (1.0f - expf(-st * 600.0f));
            ae *= 1.0f - 0.75f * fminf(fmaxf((st - 0.110f) / 0.010f, 0.0f), 1.0f);
            float acut = 3000.0f + 1500.0f * sinf(barT * 12.0f) + (act >= 2 ? 900.0f : 0.0f);
            float afc = 1.0f - expf(-6.2831853f * acut / SYN_SR);
            float rawL = 0.62f * s1 + 0.38f * s2;
            float rawR = 0.38f * s1 + 0.62f * s2;
            sy_arp_lpL += (rawL - sy_arp_lpL) * afc;
            sy_arp_lpR += (rawR - sy_arp_lpR) * afc;
            float pan = (step & 1) ? 0.72f : 0.46f;
            float amp = ae * 0.17f * arpVol;
            arpL = sy_arp_lpL * amp * (1.25f - pan);
            arpR = sy_arp_lpR * amp * (0.25f + pan);
        }

        // ---- Lead (acts 3-4) ---------------------------------------------
        float lead = 0.0f;
        {
            float target = sy_lead_on ? 1.0f : 0.0f;
            float lc = sy_lead_on ? 0.0022f : 0.0007f;
            sy_lead_env += (target - sy_lead_env) * lc;
            sy_lead_age += 1.0f;
            if (sy_lead_env > 0.0001f) {
                float ageS = sy_lead_age / SYN_SR;
                float vib = 0.0035f * sinf(ageS * 6.2831853f * 5.2f) * fminf(fmaxf((ageS - 0.12f) * 4.0f, 0.0f), 1.0f);
                float f = sy_lead_f * (1.0f + vib);
                float dt1 = f * 1.003f / SYN_SR, dt2 = f * 0.997f / SYN_SR;
                sy_lead_p1 += dt1; if (sy_lead_p1 >= 1.0f) sy_lead_p1 -= 1.0f;
                sy_lead_p2 += dt2; if (sy_lead_p2 >= 1.0f) sy_lead_p2 -= 1.0f;
                sy_lead_p3 += 0.5f * f / SYN_SR; if (sy_lead_p3 >= 1.0f) sy_lead_p3 -= 1.0f;
                float ls = 0.45f * sy_saw(sy_lead_p1, dt1) + 0.45f * sy_saw(sy_lead_p2, dt2) + 0.35f * sinf(6.2831853f * sy_lead_p3);
                sy_lead_lp += (ls - sy_lead_lp) * 0.36f;
                lead = sy_lead_lp * sy_lead_env * 0.16f;
            }
        }

        // ---- Ping-pong delay (dotted 8th) ---------------------------------
        uint32_t widx = (uint32_t)(sy_pos & (DELAY_BUF - 1));
        uint32_t ridx = (widx + DELAY_BUF - DELAY_LEN) & (DELAY_BUF - 1);
        float dlOut = sy_delayL[ridx];
        float drOut = sy_delayR[ridx];
        float sendL = arpL * 0.60f + lead * 0.35f * 0.5f;
        float sendR = arpR * 0.60f + lead * 0.35f * 0.5f;
        sy_delayL[widx] = sendL + drOut * 0.44f;
        sy_delayR[widx] = sendR + dlOut * 0.44f;
        float wetL = dlOut, wetR = drOut;

        // ---- Mix ----------------------------------------------------------
        float mixL = bassMix + padL + arpL + lead + kick + percL + wetL * 0.55f + novaB;
        float mixR = bassMix + padR + arpR + lead + kick + percR + wetR * 0.55f + novaB;
        // Master soft clipper + gentle fade-in at power-on.
        float fade = 1.0f;
        if (sy_pos < 960) fade = (float)sy_pos / 960.0f;
        mixL = tanhf(mixL * 1.05f) * 0.86f * fade;
        mixR = tanhf(mixR * 1.05f) * 0.86f * fade;
        out[2 * i] = mixL;
        out[2 * i + 1] = mixR;

        sy_pos++;
        sy_lp++;
        if (sy_lp >= SYN_LOOP) sy_lp = 0;
    }
}

#endif
