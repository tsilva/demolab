#import <AppKit/AppKit.h>
#import <AudioToolbox/AudioToolbox.h>
#import <CoreText/CoreText.h>
#import <MetalKit/MetalKit.h>
#import <mach/mach_time.h>
#include <stdatomic.h>
#include <zlib.h>
#include "score.h"
#include "shader.h"

static const double ShowDuration = 120.0;
static Score score;
static _Atomic int mute;
static AudioQueueRef queue;
static AudioQueueTimelineRef timeline;
static BOOL soundStarted;
static double wallStart;
static double clockTime;
static NSString *const IntroTitle = @"DEEP SIGNAL";
#ifdef QA
static double curtainOffset;
#else
#define curtainOffset 0.0
#endif

static void feed(void *context, AudioQueueRef q, AudioQueueBufferRef buffer) {
    unsigned frames=buffer->mAudioDataBytesCapacity/(2*sizeof(float));
    renderScore(&score,buffer->mAudioData,frames,atomic_load_explicit(&mute,memory_order_relaxed));
    buffer->mAudioDataByteSize=frames*2*sizeof(float);
    AudioQueueEnqueueBuffer(q,buffer,0,NULL);
}
static BOOL startAudio(void) {
    AudioStreamBasicDescription fmt={
        .mSampleRate=RATE, .mFormatID=kAudioFormatLinearPCM,
        .mFormatFlags=kAudioFormatFlagsNativeFloatPacked,
        .mBytesPerPacket=8, .mFramesPerPacket=1, .mBytesPerFrame=8,
        .mChannelsPerFrame=2, .mBitsPerChannel=32
    };
    if(AudioQueueNewOutput(&fmt,feed,NULL,NULL,NULL,0,&queue)) return NO;
    if(AudioQueueCreateTimeline(queue,&timeline)) return NO;
    for(int i=0;i<4;i++) {
        AudioQueueBufferRef b=NULL;
        if(AudioQueueAllocateBuffer(queue,1024*8,&b)) return NO;
        feed(NULL,queue,b);
    }
    return AudioQueueStart(queue,NULL)==0;
}
static double soundTime(void) {
    double fallback=CACurrentMediaTime()-wallStart;
    AudioTimeStamp ts={0};
    if(soundStarted && AudioQueueGetCurrentTime(queue,timeline,&ts,NULL)==0
        && (ts.mFlags&kAudioTimeStampSampleTimeValid)) {
        double seconds=ts.mSampleTime/RATE;
        if(seconds>clockTime) clockTime=seconds;
    }
    if(!soundStarted || fallback>clockTime+.6) clockTime=fallback;
    return clockTime+curtainOffset;
}

typedef struct {
    vector_float2 size;
    float t, pad;
} Uniform;

static id<MTLTexture> titleTexture(id<MTLDevice> device) {
    const size_t side=1024, stride=side*4;
    CGColorSpaceRef space=CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx=CGBitmapContextCreate(NULL,side,side,8,stride,space,
                                          (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
    CGColorSpaceRelease(space);
    if(!ctx) return nil;
    const char *names[]={
        "DEEP SIGNAL", "A TRANSMISSION FROM BELOW", "I     THE ENGINE",
        "II    BASALT SEA", "III   TORSION", "IV    BLUE HOUR",
        "V     FIRST LIGHT", "END OF TRANSMISSION"
    };
    CGContextSetTextMatrix(ctx,CGAffineTransformIdentity);
    CGContextSetRGBFillColor(ctx,1,1,1,1);
    for(int row=0;row<8;row++){
        BOOL big=row==0, centered=big||row==1||row==7;
        CTFontRef font=CTFontCreateWithName(big?CFSTR("HelveticaNeue-Thin"):CFSTR("Menlo-Regular"),
                                           big?73.:15.,NULL);
        NSDictionary *attrs=@{
            (__bridge NSString *)kCTFontAttributeName:(__bridge id)font,
            (__bridge NSString *)kCTKernAttributeName:(big?@16.:centered?@5.:@3.6),
            (__bridge NSString *)kCTForegroundColorFromContextAttributeName:@YES
        };
        NSAttributedString *lineText=[[NSAttributedString alloc]
            initWithString:[NSString stringWithUTF8String:names[row]] attributes:attrs];
        CTLineRef line=CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)lineText);
        CGFloat width=CTLineGetTypographicBounds(line,NULL,NULL,NULL);
        CGContextSetTextPosition(ctx,centered?(side-width)*.5:2.,side-row*80-(big?63.:35.));
        CTLineDraw(line,ctx);
        CFRelease(line);
        CFRelease(font);
    }
    MTLTextureDescriptor *descriptor=[MTLTextureDescriptor
        texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm width:side height:side mipmapped:NO];
    descriptor.usage=MTLTextureUsageShaderRead;
    id<MTLTexture> texture=[device newTextureWithDescriptor:descriptor];
    [texture replaceRegion:MTLRegionMake2D(0,0,side,side) mipmapLevel:0
                   withBytes:CGBitmapContextGetData(ctx) bytesPerRow:stride];
    CGContextRelease(ctx);
    return texture;
}

@interface Screen : NSObject <MTKViewDelegate>
@property(strong) id<MTLCommandQueue> commands;
@property(strong) id<MTLRenderPipelineState> pipeline;
@property(strong) id<MTLTexture> titles;
@property CGSize nativeDrawableSize;
- (instancetype)initWithDevice:(id<MTLDevice>)device format:(MTLPixelFormat)format;
- (void)encode:(id<MTLCommandBuffer>)cmd pass:(MTLRenderPassDescriptor *)pass
          at:(float)time width:(NSUInteger)width height:(NSUInteger)height;
@end
@implementation Screen
- (instancetype)initWithDevice:(id<MTLDevice>)device format:(MTLPixelFormat)format {
    if(!(self=[super init])) return nil;
    if(!device) { fputs("Metal is unavailable.\n",stderr); return nil; }
    uLongf size=shader_size;
    NSMutableData *source=[NSMutableData dataWithLength:size];
    if(uncompress(source.mutableBytes,&size,shader_blob,sizeof shader_blob)!=Z_OK) return nil;
    NSString *code=[[NSString alloc] initWithData:source encoding:NSUTF8StringEncoding];
    NSError *error=nil;
    id<MTLLibrary> library=[device newLibraryWithSource:code options:nil error:&error];
    if(!library) { fputs(error.localizedDescription.UTF8String,stderr); return nil; }
    MTLRenderPipelineDescriptor *pipeline=[MTLRenderPipelineDescriptor new];
    pipeline.vertexFunction=[library newFunctionWithName:@"triangle"];
    pipeline.fragmentFunction=[library newFunctionWithName:@"film"];
    pipeline.colorAttachments[0].pixelFormat=format;
    self.pipeline=[device newRenderPipelineStateWithDescriptor:pipeline error:&error];
    if(!self.pipeline) { fputs(error.localizedDescription.UTF8String,stderr); return nil; }
    self.commands=[device newCommandQueue];
    self.titles=titleTexture(device);
    if(!self.titles || !self.commands) return nil;
    return self;
}
- (void)encode:(id<MTLCommandBuffer>)cmd pass:(MTLRenderPassDescriptor *)pass
          at:(float)time width:(NSUInteger)width height:(NSUInteger)height {
    Uniform uniforms={(vector_float2){width,height},time,0};
    id<MTLRenderCommandEncoder> encoder=[cmd renderCommandEncoderWithDescriptor:pass];
    [encoder setRenderPipelineState:self.pipeline];
    [encoder setFragmentBytes:&uniforms length:sizeof(uniforms) atIndex:0];
    [encoder setFragmentTexture:self.titles atIndex:0];
    [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    [encoder endEncoding];
}
- (void)mtkView:(MTKView *)view drawableSizeWillChange:(CGSize)size {}
- (void)drawInMTKView:(MTKView *)view {
    double t=soundTime();
    CGSize size=self.nativeDrawableSize;
    if(((t>=33.75 && t<52.5) || (t>=75. && t<93.75)) && size.width>1152.) {
        size=CGSizeMake(1152.,round(size.height*1152./size.width));
    }
    if(!CGSizeEqualToSize(view.drawableSize,size)) view.drawableSize=size;
    if(t>=ShowDuration) { [NSApp terminate:nil]; return; }
    MTLRenderPassDescriptor *pass=view.currentRenderPassDescriptor;
    id<CAMetalDrawable> drawable=view.currentDrawable;
    if(!pass||!drawable) return;
    id<MTLCommandBuffer> cmd=[self.commands commandBuffer];
    [self encode:cmd pass:pass at:(float)t width:drawable.texture.width height:drawable.texture.height];
    [cmd presentDrawable:drawable];
    [cmd commit];
}
@end

@interface Theater : NSWindow
@end
@implementation Theater
- (BOOL)canBecomeKeyWindow { return YES; }
@end

#ifdef QA
static int scoreFile(const char *path) {
    FILE *f=fopen(path,"wb");
    if(!f) return 1;
    float out[9600];
    for(unsigned i=0;i<(unsigned)ShowDuration*10;i++){
        renderScore(&score,out,4800,0);
        if(fwrite(out,sizeof(float),9600,f)!=9600){ fclose(f); return 1; }
    }
    return fclose(f)!=0;
}
static int frameFiles(Screen *screen, id<MTLDevice> device, const char *path) {
    NSUInteger w=1280,h=800;
    MTLTextureDescriptor *td=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm
                             width:w height:h mipmapped:NO];
    td.usage=MTLTextureUsageRenderTarget;
    id<MTLTexture> frame=[device newTextureWithDescriptor:td];
    MTLRenderPassDescriptor *pass=[MTLRenderPassDescriptor renderPassDescriptor];
    pass.colorAttachments[0].texture=frame;
    pass.colorAttachments[0].loadAction=MTLLoadActionDontCare;
    pass.colorAttachments[0].storeAction=MTLStoreActionStore;
    const float samples[]={0,7,12,17.4,22,28,37,42,49,56,62,69,79,85,91,97,103,106.9,107.8,109,111,115,119};
    for(unsigned i=0;i<sizeof samples/sizeof samples[0];i++) @autoreleasepool {
        float t=samples[i];
        id<MTLCommandBuffer> cmd=[screen.commands commandBuffer];
        [screen encode:cmd pass:pass at:t width:w height:h];
        [cmd commit];
        [cmd waitUntilCompleted];
        if(cmd.status==MTLCommandBufferStatusError) {
            fprintf(stderr,"%s\n",cmd.error.localizedDescription.UTF8String);
            return 1;
        }
        NSBitmapImageRep *bitmap=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
            pixelsWide:w pixelsHigh:h bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES
            isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bitmapFormat:NSBitmapFormatAlphaNonpremultiplied
            bytesPerRow:w*4 bitsPerPixel:32];
        [frame getBytes:bitmap.bitmapData bytesPerRow:w*4 fromRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0];
        NSData *png=[bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
        NSString *file=[NSString stringWithFormat:@"%s/%02d.png",path,(int)t];
        if(![png writeToFile:file atomically:YES]) return 1;
        printf("%5.1fs  %5.2f ms GPU\n",t,1000.*(cmd.GPUEndTime-cmd.GPUStartTime));
    }
    return 0;
}
#endif

int main(int argc,const char *argv[]) {
    @autoreleasepool {
        score.noise=0x913de3;
#ifdef QA
        if(argc==3 && !strcmp(argv[1],"--score")) return scoreFile(argv[2]);
        if(argc==2 && !strcmp(argv[1],"--curtain")) {
            curtainOffset=117.;
            score.frame=(uint64_t)(curtainOffset*RATE);
        }
#endif
        id<MTLDevice> device=MTLCreateSystemDefaultDevice();
        MTLPixelFormat format=MTLPixelFormatBGRA8Unorm;
#ifdef QA
        if(argc==3 && !strcmp(argv[1],"--frames")) format=MTLPixelFormatRGBA8Unorm;
#endif
        __attribute__((objc_precise_lifetime)) Screen *screen=[[Screen alloc] initWithDevice:device format:format];
        if(!screen) { fputs("\nCould not initialize Deep Signal.\n",stderr); return 1; }
#ifdef QA
        if(argc==3 && !strcmp(argv[1],"--frames")) return frameFiles(screen,device,argv[2]);
#endif
        NSApplication *app=[NSApplication sharedApplication];
        [app setActivationPolicy:NSApplicationActivationPolicyRegular];
        [app finishLaunching];
        [app setPresentationOptions:NSApplicationPresentationAutoHideMenuBar|NSApplicationPresentationAutoHideDock];
        NSRect bounds=NSScreen.mainScreen.frame;
        if(bounds.size.height<1) return 1;
        __attribute__((objc_precise_lifetime)) Theater *window=[[Theater alloc] initWithContentRect:bounds styleMask:NSWindowStyleMaskBorderless
                                                    backing:NSBackingStoreBuffered defer:NO];
        window.title=IntroTitle;
        window.backgroundColor=NSColor.blackColor;
        window.level=NSNormalWindowLevel;
        window.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces|NSWindowCollectionBehaviorFullScreenAuxiliary;
        MTKView *view=[[MTKView alloc] initWithFrame:(NSRect){NSZeroPoint,bounds.size} device:device];
        view.colorPixelFormat=format;
        view.framebufferOnly=YES;
        view.autoResizeDrawable=NO;
        view.preferredFramesPerSecond=60;
        CGFloat scale=fmin(1.0,1280./bounds.size.width);
        screen.nativeDrawableSize=CGSizeMake(round(bounds.size.width*scale),round(bounds.size.height*scale));
        view.drawableSize=screen.nativeDrawableSize;
        view.delegate=screen;
        window.contentView=view;
        [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown handler:^NSEvent *(NSEvent *event){
            if(event.keyCode==53 || (event.keyCode==12 && (event.modifierFlags&NSEventModifierFlagCommand))) {
                [NSApp terminate:nil];
                return nil;
            }
            if(event.keyCode==46){
                if(!event.isARepeat) atomic_fetch_xor_explicit(&mute,1,memory_order_relaxed);
                return nil;
            }
            return event;
        }];
        [window makeKeyAndOrderFront:nil];
        [app activate];
        [NSCursor setHiddenUntilMouseMoves:YES];
        wallStart=CACurrentMediaTime();
        soundStarted=startAudio();
        if(!soundStarted) fputs("Audio output is unavailable.\n",stderr);
        [NSTimer scheduledTimerWithTimeInterval:.25 repeats:YES block:^(NSTimer *timer) {
            if(soundTime()>=ShowDuration) [NSApp terminate:nil];
        }];
        [app run];
        return 0;
    }
}
