#import <Cocoa/Cocoa.h>
#import <MetalKit/MetalKit.h>
#import <AudioToolbox/AudioToolbox.h>
#import <QuartzCore/QuartzCore.h>
#include <math.h>
#include "shader.h"
#define SR 44100
static double audioFrame=0;
static void audioCallback(void *ctx, AudioQueueRef q, AudioQueueBufferRef b){
    float *out=(float *)b->mAudioData; const int frames=1024;
    static const int notes[]={0,7,10,12, 0,7,15,12, 3,10,15,12, 5,12,17,15};
    for(int i=0;i<frames;i++){
        double t=audioFrame++/SR, beat=t*2., step=beat*2.; int n=(int)step; double f=step-floor(step), env=exp(-f*5.5);
        double hz=55.*pow(2.,notes[n%16]/12.); double bass=sin(6.283185307*hz*t)*env*.18;
        double arp=(sin(6.283185307*hz*4*t)+.35*sin(6.283185307*hz*8.01*t))*env*.065;
        double k=fmod(beat,1.), kick=sin(6.283185307*(48.*t-7.*exp(-k*20.)))*exp(-k*13.)*.28;
        double h=fmod(beat*2.,1.); unsigned x=(unsigned)audioFrame; x^=x<<13;x^=x>>17;x^=x<<5; double noise=((x&65535)/32768.-1.);
        double hat=noise*exp(-h*35.)*.035; double pad=(sin(6.283185307*55*t)+sin(6.283185307*82.41*t)+sin(6.283185307*110.1*t))*.025;
        double fade=fmin(1.,t/2.); double v=tanh((bass+arp+kick+hat+pad)*fade); out[i*2]=v;out[i*2+1]=v;
    } b->mAudioDataByteSize=frames*2*sizeof(float); AudioQueueEnqueueBuffer(q,b,0,NULL);
}
typedef struct { vector_float2 res; float time; } Uniforms;
@interface DemoView : MTKView
@property id<MTLCommandQueue> queue;
@property id<MTLRenderPipelineState> pipeline;
@property CFTimeInterval start;
@end
@implementation DemoView
- (BOOL)acceptsFirstResponder{return YES;}
- (void)keyDown:(NSEvent *)e { if(e.keyCode==53 || [[e charactersIgnoringModifiers] isEqualToString:@"q"]) [NSApp terminate:nil]; else if([[e charactersIgnoringModifiers] isEqualToString:@"f"]) [self.window toggleFullScreen:nil]; }
- (void)mtkView:(MTKView *)view drawableSizeWillChange:(CGSize)size {}
- (void)drawInMTKView:(MTKView *)view {
    MTLRenderPassDescriptor *pass=view.currentRenderPassDescriptor; id<CAMetalDrawable> drawable=view.currentDrawable; if(!pass||!drawable)return;
    Uniforms u={(vector_float2){view.drawableSize.width,view.drawableSize.height},(float)(CACurrentMediaTime()-self.start)};
    id<MTLCommandBuffer> cb=[self.queue commandBuffer]; id<MTLRenderCommandEncoder> enc=[cb renderCommandEncoderWithDescriptor:pass];
    [enc setRenderPipelineState:self.pipeline]; [enc setFragmentBytes:&u length:sizeof(u) atIndex:0]; [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3]; [enc endEncoding]; [cb presentDrawable:drawable]; [cb commit];
}
@end
@interface App : NSObject
@property NSWindow *window;
@property DemoView *view;
@property AudioQueueRef audio;
@end
@implementation App
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender{return YES;}
- (void)applicationDidFinishLaunching:(NSNotification *)n {
 id<MTLDevice> dev=MTLCreateSystemDefaultDevice(); if(!dev){NSLog(@"Metal is unavailable");[NSApp terminate:nil];return;}
 NSError *error=nil; id<MTLLibrary> lib=[dev newLibraryWithSource:[NSString stringWithUTF8String:shaderSource] options:nil error:&error]; if(!lib){NSLog(@"Shader compilation failed: %@",error);[NSApp terminate:nil];return;}
 MTLRenderPipelineDescriptor *pd=[MTLRenderPipelineDescriptor new]; pd.vertexFunction=[lib newFunctionWithName:@"vertexMain"];pd.fragmentFunction=[lib newFunctionWithName:@"fragmentMain"];pd.colorAttachments[0].pixelFormat=MTLPixelFormatBGRA8Unorm;
 id<MTLRenderPipelineState> pipe=[dev newRenderPipelineStateWithDescriptor:pd error:&error];if(!pipe){NSLog(@"Pipeline failed: %@",error);[NSApp terminate:nil];return;}
 NSScreen *screen=NSScreen.mainScreen; NSRect frame=screen.visibleFrame; CGFloat w=MIN(frame.size.width*.85,1440),h=MIN(frame.size.height*.85,900);
 self.window=[[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,w,h) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
 self.window.title=@"SINGULARITY | 64K"; self.window.delegate=(id<NSWindowDelegate>)self; [self.window center];
 self.view=[[DemoView alloc] initWithFrame:NSMakeRect(0,0,w,h) device:dev]; self.view.delegate=(id<MTKViewDelegate>)self.view; self.view.queue=[dev newCommandQueue];self.view.pipeline=pipe;self.view.preferredFramesPerSecond=60;self.view.start=CACurrentMediaTime();self.window.contentView=self.view; [self.window makeFirstResponder:self.view];[self.window makeKeyAndOrderFront:nil];
 AudioStreamBasicDescription fmt={0};fmt.mSampleRate=SR;fmt.mFormatID=kAudioFormatLinearPCM;fmt.mFormatFlags=kAudioFormatFlagIsFloat|kAudioFormatFlagIsPacked;fmt.mBytesPerPacket=8;fmt.mFramesPerPacket=1;fmt.mBytesPerFrame=8;fmt.mChannelsPerFrame=2;fmt.mBitsPerChannel=32;
 if(AudioQueueNewOutput(&fmt,audioCallback,NULL,NULL,NULL,0,&_audio)==noErr){for(int i=0;i<3;i++){AudioQueueBufferRef b; if(AudioQueueAllocateBuffer(_audio,1024*8,&b)==noErr)audioCallback(NULL,_audio,b);}AudioQueueStart(_audio,NULL);}
 [NSApp activateIgnoringOtherApps:YES];
}
- (void)applicationWillTerminate:(NSNotification *)n {if(_audio)AudioQueueDispose(_audio,true);}
@end
int main(int argc,const char **argv){@autoreleasepool{[NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];App *app=[App new];NSApp.delegate=(id<NSApplicationDelegate>)app;[NSApp run];}return 0;}
