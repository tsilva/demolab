// SINGULARITY — native arm64 demo. Pure C + runtime Objective-C messaging.
// Visuals: Metal fragment shader compiled from the embedded string at launch.
// Audio: procedural 125 BPM synthesizer (see synth.h), no assets anywhere.
#include <stdint.h>
#include <stddef.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include <math.h>
#include <time.h>
#include <zlib.h>
#include <AudioToolbox/AudioToolbox.h>
#include "synth.h"
#include "shaders.inc"

typedef void *id;
typedef void *SEL;
typedef void *Class;
typedef void (*IMP)(void);
typedef signed char BOOL;
typedef long NSInteger;
typedef unsigned long NSUInteger;

extern id objc_getClass(const char *);
extern SEL sel_registerName(const char *);
extern void objc_msgSend(void);
extern Class objc_allocateClassPair(Class, const char *, size_t);
extern void objc_registerClassPair(Class);
extern BOOL class_addMethod(Class, SEL, IMP, const char *);
extern id MTLCreateSystemDefaultDevice(void);
extern int CGDisplayHideCursor(uint32_t);
extern int CGDisplayShowCursor(uint32_t);

#define S(x) sel_registerName(x)
#define M0(T,o,n) ((T(*)(id,SEL))objc_msgSend)((id)(o),S(n))
#define M1(T,o,n,a) ((T(*)(id,SEL,__typeof__(a)))objc_msgSend)((id)(o),S(n),a)
#define M2(T,o,n,a,b) ((T(*)(id,SEL,__typeof__(a),__typeof__(b)))objc_msgSend)((id)(o),S(n),a,b)
#define M3(T,o,n,a,b,c) ((T(*)(id,SEL,__typeof__(a),__typeof__(b),__typeof__(c)))objc_msgSend)((id)(o),S(n),a,b,c)
#define M4(T,o,n,a,b,c,d) ((T(*)(id,SEL,__typeof__(a),__typeof__(b),__typeof__(c),__typeof__(d)))objc_msgSend)((id)(o),S(n),a,b,c,d)
#define M5(T,o,n,a,b,c,d,e) ((T(*)(id,SEL,__typeof__(a),__typeof__(b),__typeof__(c),__typeof__(d),__typeof__(e)))objc_msgSend)((id)(o),S(n),a,b,c,d,e)

#define LOOP_SEC 61.44

typedef struct { float res[2]; float t; float pad; } Uniforms;

static id gLayer, gQueue, gPipe, gAtt, gDesc;
static id gTitle, gSub, gActLbl, gTagLbl;
static int gCurAct;
static double gBootHost;
static double gBW, gBH;
static int gDrawAct;
static const float gScales[4] = { 1.0f, 0.86f, 0.76f, 1.0f };

// Audio <-> visual clock handshake.
static volatile unsigned gSeq;
static volatile uint64_t gAnchorSamples;
static volatile double gAnchorHost;
static volatile int gAudioOn;

static double now_s(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec + (double)ts.tv_nsec * 1e-9;
}

static CGRect rect(double x, double y, double w, double h) {
    CGRect r = {{x, y}, {w, h}};
    return r;
}

static id tmpstr(const char *s) {
    return M1(id, objc_getClass("NSString"), "stringWithUTF8String:", s);
}

static void fail(const char *what, id err) {
    const char *msg = err ? M0(const char *, M0(id, err, "localizedDescription"), "UTF8String") : "";
    fprintf(stderr, "singularity: %s: %s\n", what, msg ? msg : "(unknown)");
    exit(1);
}

static OSStatus render_cb(void *ref, AudioUnitRenderActionFlags *flags, const AudioTimeStamp *ts,
                          UInt32 bus, UInt32 frames, AudioBufferList *io) {
    float *out = (float *)io->mBuffers[0].mData;
    gSeq++;
    gAnchorSamples = sy_pos;
    gAnchorHost = now_s();
    gSeq++;
    synth_render(out, (int)frames);
    gAudioOn = 1;
    return noErr;
}

static void audio_start(void) {
    AudioComponentDescription desc = { kAudioUnitType_Output, kAudioUnitSubType_DefaultOutput,
                                       kAudioUnitManufacturer_Apple, 0, 0 };
    AudioComponent comp = AudioComponentFindNext(NULL, &desc);
    if (!comp) return;
    AudioUnit unit;
    if (AudioComponentInstanceNew(comp, &unit)) return;
    AudioStreamBasicDescription fmt;
    memset(&fmt, 0, sizeof(fmt));
    fmt.mSampleRate = SYN_SR;
    fmt.mFormatID = kAudioFormatLinearPCM;
    fmt.mFormatFlags = kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked;
    fmt.mBytesPerPacket = 8;
    fmt.mFramesPerPacket = 1;
    fmt.mBytesPerFrame = 8;
    fmt.mChannelsPerFrame = 2;
    fmt.mBitsPerChannel = 32;
    if (AudioUnitSetProperty(unit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, 0, &fmt, sizeof(fmt))) return;
    AURenderCallbackStruct cb = { render_cb, NULL };
    if (AudioUnitSetProperty(unit, kAudioUnitProperty_SetRenderCallback, kAudioUnitScope_Input, 0, &cb, sizeof(cb))) return;
    if (AudioUnitInitialize(unit)) return;
    AudioOutputUnitStart(unit);
}

static id make_label(id view, CGRect frame, const char *font, double size, id color, NSInteger align, const char *text) {
    id l = M1(id, M0(id, objc_getClass("NSTextField"), "alloc"), "initWithFrame:", frame);
    M1(void, l, "setStringValue:", tmpstr(text));
    M1(void, l, "setBezeled:", (BOOL)0);
    M1(void, l, "setDrawsBackground:", (BOOL)0);
    M1(void, l, "setEditable:", (BOOL)0);
    M1(void, l, "setSelectable:", (BOOL)0);
    M1(void, l, "setFont:", M2(id, objc_getClass("NSFont"), "fontWithName:size:", tmpstr(font), size));
    M1(void, l, "setTextColor:", color);
    M1(void, l, "setAlignment:", align);
    M1(void, l, "setAlphaValue:", 1.0);
    M1(void, view, "addSubview:", l);
    return l;
}

static double smooth01(double x) {
    if (x <= 0.0) return 0.0;
    if (x >= 1.0) return 1.0;
    return x * x * (3.0 - 2.0 * x);
}

static const char *const gActTitles[4] = {
    "0 1     I G N I T I O N",
    "0 2     E V E N T   H O R I Z O N",
    "0 3     H Y P E R F R A C T A L",
    "0 4     S U P E R N O V A"
};
static const char *const gActTags[4] = {
    "N E O N   H Y P E R W A R P   /   T R A N S M I S S I O N",
    "G R A V I T A T I O N A L   L E N S I N G   /   A C C R E T I O N   D I S K",
    "M A N D E L B U L B   S E T   /   P O W E R   V A R I A B L E",
    "G A L A C T I C   B I R T H   /   S H O C K W A V E   E V E N T"
};

static void overlay(double t) {
    int act = (int)(t / 15.36);
    if (act > 3) act = 3;
    if (act != gCurAct) {
        gCurAct = act;
        M1(void, gActLbl, "setStringValue:", tmpstr(gActTitles[act]));
        M1(void, gTagLbl, "setStringValue:", tmpstr(gActTags[act]));
    }
    double local = t - (double)act * 15.36;

    double ma = smooth01(t / 0.8) * (1.0 - smooth01((t - 3.3) / 0.9));
    M1(void, gTitle, "setAlphaValue:", ma);
    M1(void, gSub, "setAlphaValue:", ma * 0.85);

    double st = (act == 0) ? 4.1 : 0.45;
    double en = st + 3.6;
    double la = smooth01((local - st) / 0.45) * (1.0 - smooth01((local - (en - 0.9)) / 0.9));
    M1(void, gActLbl, "setAlphaValue:", la);
    M1(void, gTagLbl, "setAlphaValue:", la * 0.75);
}

static double demo_time(void) {
    double t;
    if (gAudioOn) {
        unsigned s1, s2;
        uint64_t as;
        double ah;
        do {
            s1 = gSeq;
            as = gAnchorSamples;
            ah = gAnchorHost;
            s2 = gSeq;
        } while (s1 != s2 || (s1 & 1u));
        if (s1 > 0) {
            t = (double)as / SYN_SR + (now_s() - ah);
        } else {
            t = now_s() - gBootHost;
        }
    } else {
        t = now_s() - gBootHost;
    }
    t = fmod(t, LOOP_SEC);
    if (t < 0.0) t += LOOP_SEC;
    return t;
}

static void render_frame(double t) {
    id pool = M0(id, objc_getClass("NSAutoreleasePool"), "new");
    int act = (int)(t / 15.36);
    if (act > 3) act = 3;
    if (act != gDrawAct) {
        gDrawAct = act;
        CGSize ds = { gBW * gScales[act], gBH * gScales[act] };
        M1(void, gLayer, "setDrawableSize:", ds);
    }
    overlay(t);
    id drawable = M0(id, gLayer, "nextDrawable");
    if (drawable) {
        id tex = M0(id, drawable, "texture");
        M1(void, gAtt, "setTexture:", tex);
        id cb = M0(id, gQueue, "commandBuffer");
        id enc = M1(id, cb, "renderCommandEncoderWithDescriptor:", gDesc);
        M1(void, enc, "setRenderPipelineState:", gPipe);
        Uniforms u;
        u.res[0] = (float)(M0(CGSize, gLayer, "drawableSize").width);
        u.res[1] = (float)(M0(CGSize, gLayer, "drawableSize").height);
        u.t = (float)t;
        u.pad = 0.0f;
        void *up = &u;
        M3(void, enc, "setFragmentBytes:length:atIndex:", up, (NSUInteger)sizeof(u), (NSUInteger)0);
        M3(void, enc, "drawPrimitives:vertexStart:vertexCount:", (NSUInteger)3, (NSUInteger)0, (NSUInteger)3);
        M0(void, enc, "endEncoding");
        M1(void, cb, "presentDrawable:", drawable);
        M0(void, cb, "commit");
    }
    M0(void, pool, "drain");
}

static void tick(id self, SEL cmd, id timer) {
    (void)self; (void)cmd; (void)timer;
    render_frame(demo_time());
}

static BOOL win_can_key(id self, SEL cmd) { (void)self; (void)cmd; return 1; }

static void win_key_down(id self, SEL cmd, id ev) {
    (void)self; (void)cmd;
    unsigned short k = M0(unsigned short, ev, "keyCode");
    if (k == 53 || k == 12) { // esc or q
        CGDisplayShowCursor(0);
        M1(void, M0(id, objc_getClass("NSApplication"), "sharedApplication"), "terminate:", (id)0);
    }
}

int main(void) {
    gCurAct = -1; gDrawAct = -1;
    synth_init();
    audio_start();
    gBootHost = now_s();
    id pool = M0(id, objc_getClass("NSAutoreleasePool"), "new");

    // ---- Application & window ---------------------------------------------
    id app = M0(id, objc_getClass("NSApplication"), "sharedApplication");
    M1(BOOL, app, "setActivationPolicy:", (NSInteger)0);
    id scr = M0(id, objc_getClass("NSScreen"), "mainScreen");
    CGRect fr = M0(CGRect, scr, "frame");
    double W = fr.size.width, H = fr.size.height;
    if (W < 2.0 || H < 2.0) { W = 1280.0; H = 800.0; fr = rect(0, 0, W, H); }

    Class dw = objc_allocateClassPair(objc_getClass("NSWindow"), "DWin", 0);
    class_addMethod(dw, S("canBecomeKeyWindow"), (IMP)win_can_key, "c@:");
    class_addMethod(dw, S("keyDown:"), (IMP)win_key_down, "v@:@");
    objc_registerClassPair(dw);
    id win = M4(id, M0(id, dw, "alloc"), "initWithContentRect:styleMask:backing:defer:",
                fr, (NSUInteger)0, (NSUInteger)2, (BOOL)0);
    M1(void, win, "setLevel:", (NSInteger)1000);
    M1(void, win, "setOpaque:", (BOOL)1);
    M1(void, win, "setHasShadow:", (BOOL)0);
    id view = M0(id, win, "contentView");
    M1(void, view, "setWantsLayer:", (BOOL)1);
    CGRect bounds = M0(CGRect, view, "bounds");

    // ---- Metal -------------------------------------------------------------
    id dev = MTLCreateSystemDefaultDevice();
    if (!dev) fail("Metal device unavailable", (id)0);
    gQueue = M0(id, dev, "newCommandQueue");

    unsigned long rawLen = kShaderRawLen;
    char *shaderBuf = (char *)malloc(rawLen + 1);
    if (!shaderBuf || uncompress((Bytef *)shaderBuf, &rawLen, kShaderZ, kShaderZL) != Z_OK) fail("shader decompression failed", (id)0);
    shaderBuf[rawLen] = 0;
    id src = M1(id, objc_getClass("NSString"), "stringWithUTF8String:", shaderBuf);
    free(shaderBuf);
    id err = (id)0;
    id lib = M3(id, dev, "newLibraryWithSource:options:error:", src, (id)0, &err);
    if (!lib) fail("shader compilation failed", err);

    id pd = M0(id, M0(id, objc_getClass("MTLRenderPipelineDescriptor"), "alloc"), "init");
    M1(void, pd, "setVertexFunction:", M1(id, lib, "newFunctionWithName:", tmpstr("vs")));
    M1(void, pd, "setFragmentFunction:", M1(id, lib, "newFunctionWithName:", tmpstr("fs")));
    id carr = M0(id, pd, "colorAttachments");
    id ca = M1(id, carr, "objectAtIndexedSubscript:", (NSUInteger)0);
    M1(void, ca, "setPixelFormat:", (NSUInteger)80); // BGRA8Unorm
    err = (id)0;
    gPipe = M2(id, dev, "newRenderPipelineStateWithDescriptor:error:", pd, &err);
    if (!gPipe) fail("pipeline creation failed", err);

    id ml = M0(id, objc_getClass("CAMetalLayer"), "layer");
    M1(void, ml, "setDevice:", dev);
    M1(void, ml, "setPixelFormat:", (NSUInteger)80);
    M1(void, ml, "setFramebufferOnly:", (BOOL)1);
    M1(void, ml, "setOpaque:", (BOOL)1);
    M1(void, ml, "setFrame:", bounds);
    gBW = bounds.size.width; gBH = bounds.size.height;
    CGSize ds = { gBW, gBH };
    M1(void, ml, "setDrawableSize:", ds);
    M1(void, ml, "setContentsScale:", 1.0);
    M1(void, ml, "setAllowsNextDrawableTimeout:", (BOOL)1);
    M1(void, ml, "setDisplaySyncEnabled:", (BOOL)1);
    id root = M0(id, view, "layer");
    M1(void, root, "addSublayer:", ml);
    gLayer = ml;

    gDesc = M0(id, M0(id, objc_getClass("MTLRenderPassDescriptor"), "alloc"), "init");
    id arr = M0(id, gDesc, "colorAttachments");
    gAtt = M1(id, arr, "objectAtIndexedSubscript:", (NSUInteger)0);
    M1(void, gAtt, "setLoadAction:", (NSUInteger)0); // DontCare
    M1(void, gAtt, "setStoreAction:", (NSUInteger)1); // Store

    // ---- Typography overlay -------------------------------------------------
    id white = M4(id, objc_getClass("NSColor"), "colorWithCalibratedRed:green:blue:alpha:", 0.96, 0.97, 1.0, 1.0);
    id cyan  = M4(id, objc_getClass("NSColor"), "colorWithCalibratedRed:green:blue:alpha:", 0.52, 0.86, 1.0, 1.0);
    id grey  = M4(id, objc_getClass("NSColor"), "colorWithCalibratedRed:green:blue:alpha:", 0.75, 0.80, 0.88, 1.0);
    gTitle = make_label(view, rect(0.0, H * 0.495, W, 145.0), "HelveticaNeue-UltraLight", 104.0, white, 1,
                        "S I N G U L A R I T Y");
    gSub = make_label(view, rect(0.0, H * 0.495 - 26.0, W, 24.0), "Menlo-Regular", 12.0, cyan, 1,
                      "A  6 4   K I L O B Y T E   O D Y S S E Y   /   N A T I V E   A R M 6 4");
    gActLbl = make_label(view, rect(72.0, 70.0, W - 144.0, 46.0), "HelveticaNeue-Thin", 30.0, white, 0,
                         gActTitles[0]);
    gTagLbl = make_label(view, rect(74.0, 46.0, W - 148.0, 24.0), "Menlo-Regular", 11.0, cyan, 0,
                         gActTags[0]);
    make_label(view, rect(W - 372.0, 28.0, 300.0, 22.0), "Menlo-Regular", 10.5, grey, 2,
               "E S C  /  Q   E X I T");

    // ---- Show & run -----------------------------------------------------
    M1(void, win, "makeKeyAndOrderFront:", (id)0);
    M1(BOOL, app, "activateIgnoringOtherApps:", (BOOL)1);
    CGDisplayHideCursor(0);
    M2(id, M0(id, objc_getClass("NSProcessInfo"), "processInfo"), "beginActivityWithOptions:reason:",
       (uint64_t)0x10000100FFFFFFULL, tmpstr("SINGULARITY demo playback"));

    Class dt = objc_allocateClassPair(objc_getClass("NSObject"), "DTimer", 0);
    class_addMethod(dt, S("tick:"), (IMP)tick, "v@:@");
    objc_registerClassPair(dt);
    id tgt = M0(id, M0(id, dt, "alloc"), "init");
    M5(id, objc_getClass("NSTimer"), "scheduledTimerWithTimeInterval:target:selector:userInfo:repeats:",
       1.0 / 240.0, tgt, S("tick:"), (id)0, (BOOL)1);

    M0(void, pool, "drain"); // timers, window, labels all retained by AppKit now
    M0(void, app, "run");
    return 0;
}
