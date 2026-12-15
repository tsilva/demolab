#import <Cocoa/Cocoa.h>
#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>
#import <AudioToolbox/AudioToolbox.h>
#import <simd/simd.h>
#include <zlib.h>
#include <stdatomic.h>
#include <mach/mach_time.h>
#include "shader.h"
#define RATE 48000
#define LENGTH 128.
static atomic_bool muted=false;
static BOOL paused=NO,finished=NO;
static BOOL testMode=NO;
static int testFailures=0;
static double seekTime=0,startTime=0,pauseTime=0;
static uint64_t audioFrame=0;
static AudioQueueRef audioQueue;
static AudioQueueBufferRef audioBuffers[3];
static float delayL[32768],delayR[32768];
static unsigned delayPos=0,rng=0x7193ab;
static float volume=1.;
static double now(void){return CACurrentMediaTime();}
static double demoTime(void){return paused?pauseTime:now()-startTime+seekTime;}
static float smooth(float a,float b,float x){float v=fmaxf(0,fminf(1,(x-a)/(b-a)));return v*v*(3-2*v);}
static float hz(float n){return 440.*exp2f((n-69.)/12.);}
static float osc(float phase){return sinf(6.28318530718f*phase);}
static float noiseSample(void){rng^=rng<<13;rng^=rng>>17;rng^=rng<<5;return (float)(int32_t)rng/2147483648.f;}
static float pluck(double t,int side){
    if(t<0)return 0;int step=(int)(t*8.);float age=(float)(t-step*.125);
    const int sequence[16]={0,7,12,3,10,7,15,12,0,7,5,12,3,10,7,19};
    const int roots[4]={50,46,53,48};int ch=((int)(t/8))%4;
    int n=sequence[step%16];if(ch!=0&&(n==3||n==15))n++;
    float freq=hz(roots[ch]+12+n);float phase=age*freq;
    float env=(1-expf(-age*600))*expf(-age*(t<32?18:12));
    float pan=(step%4<2)==side?1:.4;
    float signal=osc(phase)+.28*osc(phase*2.)*expf(-age*15)+.09*osc(phase*3.);
    return signal*env*pan;
}
static void synth(float *out,unsigned frames){
    const int roots[4]={50,46,53,48};
    for(unsigned i=0;i<frames;i++,audioFrame++){
        double t=(double)audioFrame/RATE;float time=(float)t;int ch=((int)(t/8))%4;
        float phase=(float)(t*2-floor(t*2))*.5;int beat=(int)(t*2);
        int section=(int)(t/32);float fade=smooth(0,4,time)*(1-smooth(119,128,time));
        float energy=time<8?0:time<32?.6:time<64?1:time<72?.15:time<96?.85:.7;
        float duck=1-energy*.65*expf(-phase*12);
        float kickPhase=phase*48.+(105./28.)*(1-expf(-28*phase));
        float kick=osc(kickPhase)*expf(-phase*13)*.75;
        if(section==3&&(beat%2==1))kick=0;
        float noise=noiseSample();float eighth=(float)(t*4-floor(t*4))*.25;
        float hat=noise*expf(-eighth*105)*.095;
        float snare=(noise*.25+osc(phase*178)*.12)*expf(-phase*24)*(beat%4==2);
        if(section==1)snare+=(noise*.14)*expf(-phase*38)*(beat%2==1);
        float bassAge=(float)(t*4-floor(t*4))*.25;float bassF=hz(roots[ch]-12+(((int)(t*4)%8==7)?7:0));
        float bass=(osc(bassAge*bassF)+.28*osc(bassAge*bassF*2)+.12*osc(bassAge*bassF*3))*expf(-bassAge*6)*(1-expf(-bassAge*350))*.23*duck;
        float pads[2]={0,0};
        float chordMix=smooth(0,.45,fmodf(time,8.));
        for(int s=0;s<2;s++)for(int old=0;old<2;old++)for(int n=0;n<3;n++){
            int c=old?(ch+3)%4:ch;float gain=old?1-chordMix:chordMix;
            float midi=roots[c]+12+(n==1?(c==0?3:4):n==2?7:0);
            float f=hz(midi)*(s==0?.999:1.001);float a=osc(time*f)+.18*osc(time*f*2+.2);
            pads[s]+=a*.047*(.7+.3*osc(time*.13+n))*duck*gain;
        }
        float leadGain=time<8?0:time<32?.095:time<64?.14:time<72?.035:.14;
        for(int s=0;s<2;s++){
            float lead=pluck(t,s)+.35*pluck(t-.375,1-s)+.18*pluck(t-.75,s);
            float dry=pads[s]+lead*leadGain*duck+bass*energy+(kick+snare+hat)*energy;
            unsigned a=(delayPos+32768-(s?14237:11611))&32767;
            float wet=s?delayR[a]:delayL[a];
            float val=tanhf((dry+wet*.28)*1.15)*.64*fade;
            if(s==0)delayL[delayPos]=dry*.4+wet*.48;else delayR[delayPos]=dry*.4+wet*.48;
            out[2*i+s]=(muted||t>=LENGTH)?0:val*volume;
        }
        delayPos=(delayPos+1)&32767;
    }
}
static void audioCallback(void *ctx,AudioQueueRef q,AudioQueueBufferRef b){synth(b->mAudioData,b->mAudioDataBytesCapacity/(2*sizeof(float)));b->mAudioDataByteSize=b->mAudioDataBytesCapacity;AudioQueueEnqueueBuffer(q,b,0,NULL);}
static void startAudio(void){
    AudioStreamBasicDescription fmt={0};fmt.mSampleRate=RATE;fmt.mFormatID=kAudioFormatLinearPCM;fmt.mFormatFlags=kAudioFormatFlagIsFloat|kAudioFormatFlagIsPacked;fmt.mBytesPerPacket=8;fmt.mFramesPerPacket=1;fmt.mBytesPerFrame=8;fmt.mChannelsPerFrame=2;fmt.mBitsPerChannel=32;
    OSStatus status=AudioQueueNewOutput(&fmt,audioCallback,NULL,NULL,NULL,0,&audioQueue);
    if(status){fprintf(stderr,"Audio unavailable (%d); continuing silently.\n",(int)status);audioQueue=NULL;return;}
    for(int i=0;i<3;i++){AudioQueueAllocateBuffer(audioQueue,4096,&audioBuffers[i]);audioCallback(NULL,audioQueue,audioBuffers[i]);}
    AudioQueueStart(audioQueue,NULL);
}
static void stopAudio(void){if(audioQueue){AudioQueueStop(audioQueue,true);AudioQueueDispose(audioQueue,true);audioQueue=NULL;}}
struct Uniforms { vector_float2 resolution; float time,volume; };
static id<MTLDevice> device;
static id<MTLCommandQueue> queue;
static id<MTLRenderPipelineState> scenePSO,postPSO;
static id<MTLTexture> hdr;
static BOOL initMetal(void){
    device=MTLCreateSystemDefaultDevice();if(!device){fprintf(stderr,"A Metal-capable GPU is required.\n");return NO;}
    queue=[device newCommandQueue];unsigned long n=SHADER_RAW_SIZE;char *src=calloc(n+1,1);
    if(uncompress((Bytef*)src,&n,shaderData,sizeof(shaderData))!=Z_OK){free(src);return NO;}
    NSError *error=nil;MTLCompileOptions *opt=[MTLCompileOptions new];opt.fastMathEnabled=YES;
    id<MTLLibrary> lib=[device newLibraryWithSource:[NSString stringWithUTF8String:src] options:opt error:&error];free(src);
    if(!lib){fprintf(stderr,"Shader error: %s\n",error.localizedDescription.UTF8String);return NO;}
    MTLRenderPipelineDescriptor *desc=[MTLRenderPipelineDescriptor new];desc.vertexFunction=[lib newFunctionWithName:@"vertexMain"];
    desc.fragmentFunction=[lib newFunctionWithName:@"sceneMain"];desc.colorAttachments[0].pixelFormat=MTLPixelFormatRGBA16Float;
    scenePSO=[device newRenderPipelineStateWithDescriptor:desc error:&error];
    desc.fragmentFunction=[lib newFunctionWithName:@"postMain"];desc.colorAttachments[0].pixelFormat=MTLPixelFormatBGRA8Unorm;
    postPSO=[device newRenderPipelineStateWithDescriptor:desc error:&error];
    if(!scenePSO||!postPSO){fprintf(stderr,"Pipeline error: %s\n",error.localizedDescription.UTF8String);return NO;}
    fprintf(stderr,"LACUNA | %s | arm64 | 128 seconds\n",device.name.UTF8String);return YES;
}
static void render(id<MTLTexture> target,float t,id<CAMetalDrawable> drawable,BOOL wait){
    NSUInteger w=target.width,h=target.height;NSUInteger rw=MIN(w,1440),rh=(NSUInteger)((double)h*rw/w);
    if(!hdr||hdr.width!=rw||hdr.height!=rh){MTLTextureDescriptor *d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA16Float width:rw height:rh mipmapped:NO];d.usage=MTLTextureUsageRenderTarget|MTLTextureUsageShaderRead;d.storageMode=MTLStorageModePrivate;hdr=[device newTextureWithDescriptor:d];}
    struct Uniforms u={{(float)w,(float)h},t,1};
    id<MTLCommandBuffer> cb=[queue commandBuffer];
    MTLRenderPassDescriptor *pass=[MTLRenderPassDescriptor renderPassDescriptor];pass.colorAttachments[0].texture=hdr;pass.colorAttachments[0].loadAction=MTLLoadActionDontCare;pass.colorAttachments[0].storeAction=MTLStoreActionStore;
    id<MTLRenderCommandEncoder> enc=[cb renderCommandEncoderWithDescriptor:pass];[enc setRenderPipelineState:scenePSO];[enc setFragmentBytes:&u length:sizeof(u) atIndex:0];[enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];[enc endEncoding];
    pass.colorAttachments[0].texture=target;enc=[cb renderCommandEncoderWithDescriptor:pass];[enc setRenderPipelineState:postPSO];[enc setFragmentBytes:&u length:sizeof(u) atIndex:0];[enc setFragmentTexture:hdr atIndex:0];[enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];[enc endEncoding];
    if(drawable)[cb presentDrawable:drawable];[cb commit];if(wait){[cb waitUntilCompleted];if(cb.status==MTLCommandBufferStatusError){fprintf(stderr,"GPU error: %s\n",cb.error.localizedDescription.UTF8String);exit(1);}}
}
static BOOL saveFrame(float t,NSString *path){
    int w=1440,h=900;MTLTextureDescriptor *d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:w height:h mipmapped:NO];d.usage=MTLTextureUsageRenderTarget;d.storageMode=MTLStorageModeShared;id<MTLTexture> out=[device newTextureWithDescriptor:d];render(out,t,nil,YES);
    unsigned char *pixels=malloc(w*h*4);[out getBytes:pixels bytesPerRow:w*4 fromRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0];
    NSBitmapImageRep *im=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:w pixelsHigh:h bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:w*4 bitsPerPixel:32];unsigned char *dst=im.bitmapData;
    for(int i=0;i<w*h;i++){dst[4*i]=pixels[4*i+2];dst[4*i+1]=pixels[4*i+1];dst[4*i+2]=pixels[4*i];dst[4*i+3]=255;}free(pixels);
    return [[im representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:path atomically:YES];
}
@interface DemoView : NSView
@end
@implementation DemoView
-(BOOL)acceptsFirstResponder{return YES;}
-(void)keyDown:(NSEvent*)e{
    NSString *key=e.charactersIgnoringModifiers.lowercaseString;
    if(e.keyCode==53||[key isEqual:@"q"]){[NSApp terminate:nil];}
    if([key isEqual:@"f"])[self.window toggleFullScreen:nil];
    if([key isEqual:@"m"])muted=!muted;
    if([key isEqual:@" "]){if(paused){startTime=now();seekTime=pauseTime;paused=NO;if(audioQueue)AudioQueueStart(audioQueue,NULL);}else{pauseTime=demoTime();paused=YES;if(audioQueue)AudioQueuePause(audioQueue);}}
    if([key isEqual:@"r"]){stopAudio();audioFrame=0;rng=0x7193ab;delayPos=0;memset(delayL,0,sizeof(delayL));memset(delayR,0,sizeof(delayR));paused=NO;finished=NO;seekTime=0;startAudio();startTime=now();}
}
@end
@interface App : NSObject
@property NSWindow *window;
@property CAMetalLayer *metalLayer;
@property NSTimer *timer;
@end
@implementation App
-(void)applicationDidFinishLaunching:(NSNotification*)n{
    [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    NSRect screen=NSScreen.mainScreen.visibleFrame;CGFloat width=MIN(1440.,screen.size.width*.9),height=width*.625;
    self.window=[[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,width,height) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskResizable|NSWindowStyleMaskMiniaturizable backing:NSBackingStoreBuffered defer:NO];
    self.window.title=@"LACUNA | 64K     F fullscreen   Space pause   M mute   R restart   Esc quit";self.window.backgroundColor=NSColor.blackColor;self.window.delegate=(id)self;self.window.minSize=NSMakeSize(640,400);self.window.aspectRatio=NSMakeSize(16,10);self.window.collectionBehavior=NSWindowCollectionBehaviorFullScreenPrimary;
    DemoView *view=[[DemoView alloc] initWithFrame:NSMakeRect(0,0,width,height)];view.wantsLayer=YES;
    self.metalLayer=[CAMetalLayer layer];self.metalLayer.device=device;self.metalLayer.pixelFormat=MTLPixelFormatBGRA8Unorm;self.metalLayer.framebufferOnly=YES;self.metalLayer.displaySyncEnabled=YES;self.metalLayer.maximumDrawableCount=2;view.layer=self.metalLayer;self.window.contentView=view;
    [self.window center];[self.window makeKeyAndOrderFront:nil];[self.window makeFirstResponder:view];[NSApp activateIgnoringOtherApps:YES];
    startAudio();startTime=now();if(testMode)[self performSelector:@selector(runChecks) withObject:nil afterDelay:1.];self.timer=[NSTimer timerWithTimeInterval:1./60 target:self selector:@selector(tick:) userInfo:nil repeats:YES];[[NSRunLoop mainRunLoop] addTimer:self.timer forMode:NSRunLoopCommonModes];
}
-(void)key:(NSString*)key code:(unsigned short)code{
    NSEvent *e=[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:self.window.windowNumber context:nil characters:key charactersIgnoringModifiers:key isARepeat:NO keyCode:code];
    [(DemoView*)self.window.contentView keyDown:e];
}
-(void)runChecks{
    [self key:@" " code:49];double t=demoTime();
    if(!paused||fabs(demoTime()-t)>.0001)testFailures++;
    [self key:@" " code:49];if(paused)testFailures++;
    BOOL before=muted;[self key:@"m" code:46];if(muted==before)testFailures++;[self key:@"m" code:46];
    [self key:@"r" code:15];if(demoTime()>.2||finished||paused)testFailures++;
    [self key:@"f" code:3];[self performSelector:@selector(checkFullscreen) withObject:nil afterDelay:2.];
}
-(void)checkFullscreen{
    if(!(self.window.styleMask&NSWindowStyleMaskFullScreen))testFailures++;
    [self key:@"f" code:3];[self performSelector:@selector(finishChecks) withObject:nil afterDelay:2.];
}
-(void)finishChecks{
    if(self.window.styleMask&NSWindowStyleMaskFullScreen)testFailures++;
    fprintf(stderr,"NATIVE CHECKS: %s (%d failures). Window, Metal presentation, pause/resume, mute, restart, fullscreen enter/exit.\n",testFailures?"FAILED":"PASSED",testFailures);
    if(testFailures){[self.timer invalidate];stopAudio();exit(1);}
    [self key:@"q" code:12];
}
-(void)tick:(NSTimer*)timer{
    @autoreleasepool{
        float t=demoTime();if(t>=LENGTH){if(!finished){finished=YES;stopAudio();self.window.title=@"LACUNA | END     R replay   Esc quit";}return;}if(paused||self.window.miniaturized)return;
        NSSize size=self.window.contentView.bounds.size;CGFloat scale=self.window.backingScaleFactor;double factor=MIN(scale,1920./MAX(1.,size.width));self.metalLayer.drawableSize=CGSizeMake(size.width*factor,size.height*factor);
        id<CAMetalDrawable> drawable=[self.metalLayer nextDrawable];if(drawable)render(drawable.texture,t,drawable,NO);
    }
}
-(BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication*)app{return YES;}
-(void)applicationWillTerminate:(NSNotification*)n{[self.timer invalidate];stopAudio();}
@end
static int wav(NSString *path){
    FILE *f=fopen(path.fileSystemRepresentation,"wb");if(!f)return 1;
    uint32_t bytes=(uint32_t)(LENGTH*RATE*4);uint32_t header[]={0x46464952,bytes+36,0x45564157,0x20746d66,16,0x00020001,RATE,RATE*4,0x00100004,0x61746164,bytes};fwrite(header,1,44,f);
    float b[1024];int16_t pcm[1024];for(unsigned i=0;i<(unsigned)(LENGTH*RATE);i+=512){synth(b,512);for(int j=0;j<1024;j++)pcm[j]=(int16_t)(fmaxf(-1,fminf(1,b[j]))*32767);fwrite(pcm,2,1024,f);}fclose(f);return 0;
}
int main(int argc,char **argv){
    @autoreleasepool{
        if(argc>1&&!strcmp(argv[1],"--help")){puts("LACUNA / a 64K realtime audiovisual demo / Apple Silicon\n128 seconds. Original procedural graphics and synthesized stereo audio.\nF fullscreen | Space pause | M mute | R restart | Esc/Q quit\n--render SECONDS FILE.png   Render a still without opening a window.\n--wav FILE.wav             Synthesize the complete soundtrack.\n--silent                   Start with audio muted.\n--benchmark                Measure GPU render time for each chapter.\n--self-test                Exercise native window and keyboard controls.");return 0;}
        if(argc==3&&!strcmp(argv[1],"--wav"))return wav([NSString stringWithUTF8String:argv[2]]);
        if(!initMetal())return 1;
        if(argc==4&&!strcmp(argv[1],"--render")){double t=strtod(argv[2],NULL);if(!isfinite(t)||t<0||t>128)return 2;return saveFrame(t,[NSString stringWithUTF8String:argv[3]])?0:1;}
        if(argc==2&&!strcmp(argv[1],"--benchmark")){
            MTLTextureDescriptor *d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:1440 height:900 mipmapped:NO];d.usage=MTLTextureUsageRenderTarget;id<MTLTexture> out=[device newTextureWithDescriptor:d];
            for(int s=0;s<4;s++){render(out,16+s*32,nil,YES);double a=now();for(int j=0;j<12;j++)render(out,16+s*32+j*.016,nil,YES);fprintf(stderr,"Chapter %d: %.2f ms/frame at 1440x900\n",s+1,(now()-a)/12*1000);}return 0;
        }
        if(argc==2&&!strcmp(argv[1],"--silent"))muted=YES;
        if(argc==2&&!strcmp(argv[1],"--self-test")){testMode=YES;muted=YES;}
        [NSApplication sharedApplication];App *app=[App new];NSApp.delegate=(id)app;[NSApp run];
    }return testFailures?1:0;
}
