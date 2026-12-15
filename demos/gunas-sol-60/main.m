#import <Cocoa/Cocoa.h>
#import <MetalKit/MetalKit.h>
#import <AudioToolbox/AudioToolbox.h>
#import <mach/mach_time.h>
#include <math.h>
#include <stdint.h>

static const char *shaderSource =
#include "shader.inc"
;

typedef struct { float resolution[2], time, beat; } Uniforms;
static AudioQueueRef audioQueue;
static uint64_t sampleClock;
static CFAbsoluteTime epoch;
static NSTextField *headline, *caption, *credit;
static int lastScene = -1;

static inline float fractf(float x) { return x-floorf(x); }
static inline float sine(float phase) { return sinf(6.28318530718f*phase); }
static float hz(int midi) { return 440.0f*powf(2.0f,(midi-69)/12.0f); }
static float tone(float t, int midi) { return sine(t*hz(midi)); }
static float randwave(uint64_t n) {
    uint32_t v=(uint32_t)n*747796405u+2891336453u;
    v=((v>>((v>>28)+4))^v)*277803737u;
    return (float)(int32_t)((v>>22)^v)/2147483648.0f;
}
static void audioCallback(void *ctx, AudioQueueRef q, AudioQueueBufferRef b) {
    const int frames=1024, bpm=128;
    const float step=60.0f/(bpm*4.0f);
    static const int melody[16]={74,77,81,79,74,72,77,81, 86,81,79,77,74,77,72,69};
    static const int bass[16]={38,38,38,38,34,34,34,34,36,36,36,36,33,33,33,33};
    int16_t *dst=(int16_t *)b->mAudioData;
    for(int i=0;i<frames;i++) {
        uint64_t n=sampleClock++;
        float t=(float)n/44100.0f;
        float stepTime=t/step;
        int k=(int)floorf(stepTime);
        float s=fractf(stepTime);
        float beat=fractf(stepTime/4.0f);
        float bar=fractf(stepTime/16.0f);
        float phase=fractf(t*hz(melody[k&15]));
        float lead=(sine(phase)+0.27f*sine(phase*2.0f)+0.16f*sine(phase*3.0f));
        lead*=0.11f*expf(-s*4.6f);
        float bassPhase=t*hz(bass[k&15]);
        float low=(sine(bassPhase)+0.24f*sine(bassPhase*2.0f))*0.17f*expf(-s*1.1f);
        float kickAge=beat*60.0f/bpm;
        float kick=0.46f*sine(kickAge*(94.0f-45.0f*expf(-kickAge*24.0f)))*expf(-kickAge*15.0f);
        float snareAge=fractf((stepTime-4.0f)/8.0f)*8.0f*step;
        float snare=0.0f;
        if((k&7)>=4) snare=0.15f*randwave(n)*expf(-snareAge*24.0f);
        float hatAge=fractf(stepTime/2.0f)*step*2.0f;
        float hat=0.055f*randwave(n+19)*expf(-hatAge*72.0f);
        float pad=(tone(t,62)+tone(t,65)+tone(t,69))*0.018f;
        float rise=0.025f*sinf(t*0.15f)*randwave(n+123);
        float v=lead+low+kick+snare+hat+pad+rise;
        v=tanhf(v*1.3f)*0.82f;
        int16_t sample=(int16_t)(v*32767.0f);
        dst[i*2]=sample;
        dst[i*2+1]=sample;
    }
    b->mAudioDataByteSize=frames*4;
    AudioQueueEnqueueBuffer(q,b,0,NULL);
}

static BOOL startAudio(void) {
    AudioStreamBasicDescription fmt={0};
    fmt.mSampleRate=44100;
    fmt.mFormatID=kAudioFormatLinearPCM;
    fmt.mFormatFlags=kLinearPCMFormatFlagIsSignedInteger|kLinearPCMFormatFlagIsPacked;
    fmt.mBytesPerPacket=4;
    fmt.mFramesPerPacket=1;
    fmt.mBytesPerFrame=4;
    fmt.mChannelsPerFrame=2;
    fmt.mBitsPerChannel=16;
    if(AudioQueueNewOutput(&fmt,audioCallback,NULL,NULL,NULL,0,&audioQueue)!=noErr) return NO;
    for(int i=0;i<4;i++) {
        AudioQueueBufferRef b;
        if(AudioQueueAllocateBuffer(audioQueue,4096,&b)!=noErr) return NO;
        audioCallback(NULL,audioQueue,b);
    }
    return AudioQueueStart(audioQueue,NULL)==noErr;
}

@interface DemoWindow : NSWindow @end
@implementation DemoWindow
- (void)keyDown:(NSEvent *)event {
    if(event.keyCode==53) { [NSApp terminate:nil]; return; }
    if(event.keyCode==3) { [self toggleFullScreen:nil]; return; }
    [super keyDown:event];
}
@end

@interface DemoRenderer : NSObject <MTKViewDelegate>
@property id<MTLDevice> device;
@property id<MTLCommandQueue> queue;
@property id<MTLRenderPipelineState> pipeline;
@end
@implementation DemoRenderer
- (void)mtkView:(MTKView *)view drawableSizeWillChange:(CGSize)size { (void)view; (void)size; }
- (void)drawInMTKView:(MTKView *)view {
    float t=(float)(CFAbsoluteTimeGetCurrent()-epoch);
    float loop=fmodf(t,75.0f);
    int scene=(int)(loop/25.0f);
    if(scene!=lastScene) {
        lastScene=scene;
        static NSString *heads[]={@"GUNAS DA RIBEIRA",@"AZULEJO EM CHAMAS",@"O DOURO RESPONDE"};
        static NSString *subs[]={@"PORTO, PORTUGAL  /  41°08'N 8°37'W",@"BETÃO. SAL. LUZ. BAIXO.",@"A NOITE É NOSSA."};
        headline.stringValue=heads[scene];
        caption.stringValue=subs[scene];
    }
    float local=fmodf(loop,25.0f);
    float fade=fminf(1.0f,fminf(local/1.3f,(25.0f-local)/1.3f));
    headline.alphaValue=fade;
    caption.alphaValue=fade;
    credit.alphaValue=fminf(1.0f,local/2.0f)*0.72f;
    id<CAMetalDrawable> drawable=view.currentDrawable;
    MTLRenderPassDescriptor *pass=view.currentRenderPassDescriptor;
    if(!drawable || !pass) return;
    Uniforms u={{(float)view.drawableSize.width,(float)view.drawableSize.height},t,fmodf(t*128.0f/60.0f,1.0f)};
    id<MTLCommandBuffer> cb=[self.queue commandBuffer];
    id<MTLRenderCommandEncoder> enc=[cb renderCommandEncoderWithDescriptor:pass];
    [enc setRenderPipelineState:self.pipeline];
    [enc setFragmentBytes:&u length:sizeof(u) atIndex:0];
    [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    [enc endEncoding];
    [cb presentDrawable:drawable];
    [cb commit];
}
@end

@interface DemoApp : NSObject <NSApplicationDelegate> @end
@implementation DemoApp
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender { (void)sender; return YES; }
@end

static NSTextField *makeLabel(NSRect frame,CGFloat size,NSColor *color,BOOL bold) {
    NSTextField *l=[[NSTextField alloc] initWithFrame:frame];
    l.editable=NO; l.selectable=NO; l.bezeled=NO; l.drawsBackground=NO;
    l.alignment=NSTextAlignmentCenter;
    l.textColor=color;
    l.font=[NSFont fontWithName:bold?@"Menlo-Bold":@"Menlo" size:size] ?: [NSFont systemFontOfSize:size];
    l.autoresizingMask=NSViewWidthSizable|NSViewMinYMargin;
    NSShadow *shadow=[NSShadow new];
    shadow.shadowColor=[NSColor colorWithCalibratedRed:0.0 green:0.0 blue:0.0 alpha:0.9];
    shadow.shadowBlurRadius=20; shadow.shadowOffset=NSMakeSize(0,-2);
    l.shadow=shadow;
    return l;
}

int main(void) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        DemoApp *app=[DemoApp new]; NSApp.delegate=app;
        NSRect rect=NSMakeRect(0,0,1200,675);
        DemoWindow *window=[[DemoWindow alloc] initWithContentRect:rect
            styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable|NSWindowStyleMaskResizable
            backing:NSBackingStoreBuffered defer:NO];
        window.title=@"GUNAS DA RIBEIRA DO PORTO, PORTUGAL";
        window.minSize=NSMakeSize(800,450);
        [window center];
        id<MTLDevice> device=MTLCreateSystemDefaultDevice();
        if(!device) { fprintf(stderr,"Metal device unavailable\n"); return 1; }
        NSError *error=nil;
        NSString *source=[NSString stringWithUTF8String:shaderSource];
        id<MTLLibrary> library=[device newLibraryWithSource:source options:nil error:&error];
        if(!library) { fprintf(stderr,"Metal shader: %s\n",error.localizedDescription.UTF8String); return 1; }
        MTLRenderPipelineDescriptor *desc=[MTLRenderPipelineDescriptor new];
        desc.vertexFunction=[library newFunctionWithName:@"vs"];
        desc.fragmentFunction=[library newFunctionWithName:@"fs"];
        desc.colorAttachments[0].pixelFormat=MTLPixelFormatBGRA8Unorm;
        id<MTLRenderPipelineState> pipeline=[device newRenderPipelineStateWithDescriptor:desc error:&error];
        if(!pipeline) { fprintf(stderr,"Metal pipeline: %s\n",error.localizedDescription.UTF8String); return 1; }
        MTKView *view=[[MTKView alloc] initWithFrame:rect device:device];
        view.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
        view.colorPixelFormat=MTLPixelFormatBGRA8Unorm;
        view.preferredFramesPerSecond=60;
        view.enableSetNeedsDisplay=NO;
        view.paused=NO;
        view.clearColor=MTLClearColorMake(0,0,0,1);
        DemoRenderer *renderer=[DemoRenderer new];
        renderer.device=device; renderer.queue=[device newCommandQueue]; renderer.pipeline=pipeline;
        view.delegate=renderer;
        window.contentView=view;
        headline=makeLabel(NSMakeRect(0,525,1200,82),53,[NSColor colorWithCalibratedRed:0.97 green:0.88 blue:0.70 alpha:1],YES);
        caption=makeLabel(NSMakeRect(0,493,1200,30),18,[NSColor colorWithCalibratedRed:0.29 green:0.91 blue:0.97 alpha:1],YES);
        credit=makeLabel(NSMakeRect(0,24,1200,30),13,[NSColor colorWithCalibratedRed:0.75 green:0.78 blue:0.80 alpha:1],NO);
        credit.stringValue=@"RIBEIRA  •  128 BPM  •  ESC QUIT  •  F FULLSCREEN";
        [view addSubview:headline]; [view addSubview:caption]; [view addSubview:credit];
        [window makeKeyAndOrderFront:nil];
        [NSApp activateIgnoringOtherApps:YES];
        epoch=CFAbsoluteTimeGetCurrent();
        if(!startAudio()) fprintf(stderr,"Audio unavailable, visuals continue\n");
        [NSApp run];
        if(audioQueue) { AudioQueueStop(audioQueue,true); AudioQueueDispose(audioQueue,true); }
    }
    return 0;
}
