#import <AppKit/AppKit.h>
#import <MetalKit/MetalKit.h>
#import <AVFAudio/AVFAudio.h>
#import <QuartzCore/QuartzCore.h>
#include <mach/mach_time.h>
#include <stdatomic.h>
#include <zlib.h>
#include "score.h"
#include "visual.inc"

typedef struct {float width,height,t,unused;} Frame;
static _Atomic uint64_t audioStart;
static BOOL windowed,silent;

static id<MTLRenderPipelineState> makePipeline(id<MTLDevice> device){
    uLongf len=SHADER_SIZE;
    char *bytes=malloc(len);
    if(!bytes || uncompress((Bytef*)bytes,&len,visual,sizeof(visual))!=Z_OK){free(bytes);return nil;}
    NSString *source=[[NSString alloc] initWithBytesNoCopy:bytes length:len encoding:NSUTF8StringEncoding freeWhenDone:YES];
    NSError *err=nil;
    id<MTLLibrary> lib=[device newLibraryWithSource:source options:nil error:&err];
    if(!lib){fprintf(stderr,"Metal compiler: %s\n",err.localizedDescription.UTF8String);return nil;}
    MTLRenderPipelineDescriptor *desc=[MTLRenderPipelineDescriptor new];
    desc.vertexFunction=[lib newFunctionWithName:@"screen"];
    desc.fragmentFunction=[lib newFunctionWithName:@"render"];
    desc.colorAttachments[0].pixelFormat=MTLPixelFormatBGRA8Unorm;
    id pipe=[device newRenderPipelineStateWithDescriptor:desc error:&err];
    if(!pipe)fprintf(stderr,"Metal pipeline: %s\n",err.localizedDescription.UTF8String);
    return pipe;
}
static void drawScene(id<MTLCommandBuffer> cmd,id<MTLRenderPipelineState> pipe,
                      MTLRenderPassDescriptor *pass,Frame frame){
    id<MTLRenderCommandEncoder> enc=[cmd renderCommandEncoderWithDescriptor:pass];
    [enc setRenderPipelineState:pipe];
    [enc setFragmentBytes:&frame length:sizeof(frame) atIndex:0];
    [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    [enc endEncoding];
}
@interface Stage:NSWindow
@end
@implementation Stage
-(BOOL)canBecomeKeyWindow{return YES;}
-(void)keyDown:(NSEvent*)e{
    if(e.keyCode==53 || [e.charactersIgnoringModifiers.lowercaseString isEqualToString:@"q"]){[NSApp terminate:nil];return;}
    [super keyDown:e];
}
@end
@interface Intro:NSObject<NSApplicationDelegate,MTKViewDelegate>{
    Stage *window; MTKView *view; id<MTLRenderPipelineState> pipe;
    id<MTLCommandQueue> queue; AVAudioEngine *engine;
    double start,hostSeconds; BOOL cursorHidden;
}
@end
@implementation Intro
-(void)applicationDidFinishLaunching:(NSNotification*)note{
    id<MTLDevice> device=MTLCreateSystemDefaultDevice();
    if(!device || !(pipe=makePipeline(device))){fprintf(stderr,"Umbra requires Metal.\n");[NSApp terminate:nil];return;}
    queue=[device newCommandQueue];score_prepare();
    mach_timebase_info_data_t tb;mach_timebase_info(&tb);hostSeconds=1.e-9*tb.numer/tb.denom;
    NSScreen *screen=NSScreen.mainScreen;
    NSUInteger style=windowed?(NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskResizable):NSWindowStyleMaskBorderless;
    NSRect rect=windowed?NSMakeRect(0,0,960,540):screen.frame;
    window=[[Stage alloc] initWithContentRect:rect styleMask:style backing:NSBackingStoreBuffered defer:NO];
    window.title=@"UMBRA";window.releasedWhenClosed=NO;window.backgroundColor=NSColor.blackColor;
    if(windowed)[window center];
    else{
        NSApp.presentationOptions=NSApplicationPresentationAutoHideMenuBar|NSApplicationPresentationAutoHideDock;
        window.level=NSMainMenuWindowLevel+1;
    }
    view=[[MTKView alloc] initWithFrame:window.contentView.bounds device:device];
    view.autoResizeDrawable=NO;view.preferredFramesPerSecond=60;
    view.colorPixelFormat=MTLPixelFormatBGRA8Unorm;view.delegate=self;
    window.contentView=view;[window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
    if(!windowed){[NSCursor hide];cursorHidden=YES;}
}
-(void)startSound{
    engine=[AVAudioEngine new];
    AVAudioFormat *format=[[AVAudioFormat alloc] initStandardFormatWithSampleRate:SCORE_RATE channels:2];
    AVAudioSourceNode *node=[[AVAudioSourceNode alloc] initWithFormat:format renderBlock:^OSStatus(BOOL *isSilent,const AudioTimeStamp *ts,AVAudioFrameCount n,AudioBufferList *out){
        if((ts->mFlags&kAudioTimeStampHostTimeValid) && !atomic_load_explicit(&audioStart,memory_order_relaxed))
            atomic_store_explicit(&audioStart,ts->mHostTime,memory_order_relaxed);
        score_render(out->mBuffers[0].mData,out->mBuffers[1].mData,n);
        *isSilent=NO;return noErr;
    }];
    [engine attachNode:node];[engine connect:node to:engine.mainMixerNode format:format];
    NSError *err=nil;
    if(silent)engine.mainMixerNode.outputVolume=0;
    if(![engine startAndReturnError:&err]){fprintf(stderr,"Audio unavailable: %s\n",err.localizedDescription.UTF8String);engine=nil;}
}
-(void)mtkView:(MTKView*)v drawableSizeWillChange:(CGSize)s{}
-(void)drawInMTKView:(MTKView*)v{
    CGSize size=v.bounds.size;
    if(size.width<1 || size.height<1)return;
    double scale=MIN(v.window.backingScaleFactor,1440./MAX(size.width,size.height));
    CGSize target=CGSizeMake(MAX(1,round(size.width*scale)),MAX(1,round(size.height*scale)));
    if(!CGSizeEqualToSize(v.drawableSize,target))v.drawableSize=target;
    MTLRenderPassDescriptor *pass=v.currentRenderPassDescriptor;id<CAMetalDrawable> surface=v.currentDrawable;
    if(!surface || !pass)return;
    if(start==0){[self startSound];start=CACurrentMediaTime();
        [NSTimer scheduledTimerWithTimeInterval:DURATION+.5 repeats:NO block:^(NSTimer *timer){[NSApp terminate:nil];}];}
    uint64_t origin=atomic_load_explicit(&audioStart,memory_order_relaxed);
    double time=MAX(0.,CACurrentMediaTime()-(origin?origin*hostSeconds:start));
    if(time>=DURATION){[NSApp terminate:nil];return;}
    id<MTLCommandBuffer> cmd=[queue commandBuffer];
    drawScene(cmd,pipe,pass,(Frame){target.width,target.height,time,0});
    [cmd presentDrawable:surface];[cmd commit];
}
-(BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication*)app{return YES;}
-(void)applicationWillTerminate:(NSNotification*)note{[engine stop];if(cursorHidden)[NSCursor unhide];}
@end

#ifndef QA
int main(int argc,char **argv){@autoreleasepool{
    for(int i=1;i<argc;i++){
        if(!strcmp(argv[i],"--window"))windowed=YES;
        else if(!strcmp(argv[i],"--mute"))silent=YES;
        else {puts("UMBRA  |  64K intro\nUsage: Umbra [--window] [--mute]\nEsc or Q exits.");return strcmp(argv[i],"--help")!=0;}
    }
    NSApplication *app=NSApplication.sharedApplication;
    [app setActivationPolicy:NSApplicationActivationPolicyRegular];
    Intro * __attribute__((objc_precise_lifetime)) intro=[Intro new];app.delegate=intro;
    [app run];return 0;
}}
#endif
