#import <AppKit/AppKit.h>
#import <MetalKit/MetalKit.h>
#import <AudioUnit/AudioUnit.h>
#import <CoreAudio/HostTime.h>
#import <stdatomic.h>
#import <simd/simd.h>
#import <zlib.h>
#include "shader.h"

enum { sampleRate=48000, sampleCount=80*sampleRate, sceneW=960,sceneH=540, typeW=1152,typeH=648 };
typedef struct { vector_float4 time,screen; } Frame;
float *score(void);
static float *music;
static AudioUnit output;
static _Atomic unsigned playhead;
static _Atomic unsigned lastStart;
static _Atomic uint64_t hostStart;
static bool paused,smoke;
static double wallStart,still;

static OSStatus renderAudio(void *context,AudioUnitRenderActionFlags *flags,
                            const AudioTimeStamp *stamp,UInt32 bus,UInt32 count,AudioBufferList *data) {
    unsigned cursor=atomic_load_explicit(&playhead,memory_order_relaxed);
    unsigned available=MIN(count,sampleCount-cursor);
    float *out=data->mBuffers[0].mData;
    memcpy(out,music+cursor*2,available*2*sizeof(float));
    memset(out+available*2,0,(count-available)*2*sizeof(float));
    atomic_store_explicit(&lastStart,cursor,memory_order_relaxed);
    atomic_store_explicit(&hostStart,stamp->mHostTime,memory_order_release);
    atomic_store_explicit(&playhead,cursor+available,memory_order_relaxed);
    return noErr;
}
static bool audio(void) {
    AudioComponentDescription spec={kAudioUnitType_Output,kAudioUnitSubType_DefaultOutput,kAudioUnitManufacturer_Apple,0,0};
    AudioComponent comp=AudioComponentFindNext(NULL,&spec);
    AudioUnit unit=NULL;
    if(!music||!comp||AudioComponentInstanceNew(comp,&unit)!=noErr) return false;
    AudioStreamBasicDescription fmt={sampleRate,kAudioFormatLinearPCM,
        kAudioFormatFlagIsFloat|kAudioFormatFlagIsPacked,8,1,8,2,32,0};
    AURenderCallbackStruct cb={renderAudio,NULL};
    OSStatus status=AudioUnitSetProperty(unit,kAudioUnitProperty_StreamFormat,kAudioUnitScope_Input,0,&fmt,sizeof fmt);
    if(!status) status=AudioUnitSetProperty(unit,kAudioUnitProperty_SetRenderCallback,kAudioUnitScope_Input,0,&cb,sizeof cb);
    if(!status) status=AudioUnitInitialize(unit);
    if(!status) status=AudioOutputUnitStart(unit);
    if(status) { AudioComponentInstanceDispose(unit); return false; }
    output=unit;
    return true;
}
static double position(void) {
    if(paused) return still;
    if(!output) return CACurrentMediaTime()-wallStart;
    uint64_t anchor=atomic_load_explicit(&hostStart,memory_order_acquire);
    unsigned start=atomic_load_explicit(&lastStart,memory_order_relaxed);
    if(!anchor) return atomic_load_explicit(&playhead,memory_order_relaxed)/(double)sampleRate;
    uint64_t now=AudioGetCurrentHostTime();
    double delta=now>=anchor? AudioConvertHostTimeToNanos(now-anchor)*1.e-9 : 0.;
    return MIN(80.,start/(double)sampleRate+MIN(delta,.065));
}
static void seek(double t) {
    if(output) AudioOutputUnitStop(output);
    still=fmin(79.95,fmax(0.,t));
    unsigned sample=(unsigned)(still*sampleRate);
    atomic_store(&lastStart,sample);
    atomic_store(&playhead,sample);
    atomic_store(&hostStart,0);
    wallStart=CACurrentMediaTime()-still;
    if(output&&!paused&&AudioOutputUnitStart(output)!=noErr) {
        AudioComponentInstanceDispose(output);
        output=NULL;
    }
}

static void label(NSString *text,CGFloat x,CGFloat y,CGFloat size,NSColor *color,bool mono) {
    NSFont *font=[NSFont fontWithName:mono?@"Menlo-Bold":@"HelveticaNeue-CondensedBlack" size:size];
    if(!font) font=[NSFont boldSystemFontOfSize:size];
    [text drawAtPoint:NSMakePoint(x,y) withAttributes:@{NSFontAttributeName:font,NSForegroundColorAttributeName:color,
              NSKernAttributeName:mono?@(size*.055):@(-size*.025)}];
}
static id<MTLTexture> titleTexture(id<MTLDevice> device,int i) {
    MTLTextureDescriptor *desc=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                                width:typeW height:typeH mipmapped:NO];
    desc.storageMode=MTLStorageModeShared;
    id<MTLTexture> tex=[device newTextureWithDescriptor:desc];
    CGColorSpaceRef space=CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx=CGBitmapContextCreate(NULL,typeW,typeH,8,typeW*4,space,
                                           kCGBitmapByteOrder32Little|kCGImageAlphaPremultipliedFirst);
    CGColorSpaceRelease(space);
    if(!ctx||!tex) { if(ctx) CGContextRelease(ctx); return nil; }
    [NSGraphicsContext saveGraphicsState];
    [NSGraphicsContext setCurrentContext:[NSGraphicsContext graphicsContextWithCGContext:ctx flipped:NO]];
    NSColor *paper=[NSColor colorWithDeviceRed:.98 green:.94 blue:.84 alpha:1.],
            *warm=[NSColor colorWithDeviceRed:1. green:.67 blue:.34 alpha:1.],
            *cool=[NSColor colorWithDeviceRed:.52 green:.86 blue:.99 alpha:1.];
    NSColor *accent=i==1||i==4?cool:warm;
    if(i==0) {
        label(@"GUNAS",58,156,111,paper,false);
        label(@"DA RIBEIRA",57,77,83,paper,false);
        label(@"PORTO  /  PORTUGAL",63,58,15,accent,true);
        [accent setFill]; NSRectFill(NSMakeRect(64,46,57,3));
    } else if(i==5) {
        label(@"GUNAS DA RIBEIRA",60,109,66,paper,false);
        label(@"DO PORTO",59,45,73,paper,false);
        label(@"PORTUGAL",62,32,14,accent,true);
    } else {
        NSArray *top=@[@"",@"A RUA TEM",@"DEBAIXO",@"A RIBEIRA",@"O DOURO"];
        NSArray *bottom=@[@"",@"RITMO",@"DO FERRO",@"É NOSSA",@"DEVOLVE O ECO"];
        CGFloat x=i==3?62:60;
        CGFloat y=i==3?104:80;
        label(top[i],x,y+53,49,paper,false);
        label(bottom[i],x,y,i==4?55:64,paper,false);
        [accent setFill]; NSRectFill(NSMakeRect(x+3,y-9,43,3));
    }
    label(@"RIBEIRA / 64K",968,598,13,accent,true);
    [accent setFill];
    NSRectFill(NSMakeRect(1078,585,17,2)); NSRectFill(NSMakeRect(1093,585,2,9));
    NSRectFill(NSMakeRect(57,585,17,2)); NSRectFill(NSMakeRect(57,585,2,9));
    [NSGraphicsContext restoreGraphicsState];
    [tex replaceRegion:MTLRegionMake2D(0,0,typeW,typeH) mipmapLevel:0
               withBytes:CGBitmapContextGetData(ctx) bytesPerRow:typeW*4];
    CGContextRelease(ctx);
    return tex;
}
@interface Demo : NSObject <NSApplicationDelegate,MTKViewDelegate>
@property NSWindow *window;
@property MTKView *view;
@property id<MTLDevice> device;
@property id<MTLRenderPipelineState> imagePass;
@property id<MTLRenderPipelineState> finish;
@property id<MTLCommandQueue> queue;
@property id<MTLTexture> scene;
@property NSArray<id<MTLTexture>> *titles;
@property dispatch_semaphore_t frameSlots;
@property unsigned submitted;
@end
@implementation Demo
- (BOOL)prepare {
    self.device=MTLCreateSystemDefaultDevice();
    if(!self.device) return NO;
    self.queue=[self.device newCommandQueue];
    self.frameSlots=dispatch_semaphore_create(2);
    char *source=calloc(shaderSize+1,1);
    if(!source) return NO;
    unsigned long size=shaderSize;
    if(uncompress((unsigned char *)source,&size,shaderBytes,sizeof shaderBytes)!=Z_OK) {
        free(source);
        return NO;
    }
    NSString *code=[[NSString alloc] initWithBytesNoCopy:source length:size encoding:NSUTF8StringEncoding freeWhenDone:YES];
    MTLCompileOptions *opts=[MTLCompileOptions new];
    opts.languageVersion=MTLLanguageVersion3_1;
    NSError *error=nil;
    id<MTLLibrary> lib=[self.device newLibraryWithSource:code options:opts error:&error];
    MTLRenderPipelineDescriptor *pipeline=[MTLRenderPipelineDescriptor new];
    pipeline.vertexFunction=[lib newFunctionWithName:@"triangle"];
    if(lib) {
        pipeline.fragmentFunction=[lib newFunctionWithName:@"imagePass"];
        pipeline.colorAttachments[0].pixelFormat=MTLPixelFormatRGBA16Float;
        self.imagePass=[self.device newRenderPipelineStateWithDescriptor:pipeline error:&error];
    }
    if(self.imagePass) {
        pipeline.fragmentFunction=[lib newFunctionWithName:@"finish"];
        pipeline.colorAttachments[0].pixelFormat=MTLPixelFormatBGRA8Unorm;
        self.finish=[self.device newRenderPipelineStateWithDescriptor:pipeline error:&error];
    }
    if(!self.finish) { fprintf(stderr,"Metal: %s\n",error.localizedDescription.UTF8String); return NO; }
    MTLTextureDescriptor *desc=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA16Float
                                                              width:sceneW height:sceneH mipmapped:NO];
    desc.usage=MTLTextureUsageRenderTarget|MTLTextureUsageShaderRead;
    desc.storageMode=MTLStorageModePrivate;
    self.scene=[self.device newTextureWithDescriptor:desc];
    NSMutableArray *titles=[NSMutableArray arrayWithCapacity:6];
    for(int i=0;i<6;i++) {
        id<MTLTexture> title=titleTexture(self.device,i);
        if(!title) return NO;
        [titles addObject:title];
    }
    self.titles=titles;
    return self.scene!=nil && self.queue!=nil;
}
- (id<MTLCommandBuffer>)encode:(id<MTLTexture>)target time:(double)t {
    float a=(float)target.width/target.height,desired=16.f/9.f;
    Frame f={{(float)t,0,0,0},{fmaxf(a/desired,1.f),fmaxf(desired/a,1.f),0,0}};
    id<MTLCommandBuffer> cmd=[self.queue commandBuffer];
    MTLRenderPassDescriptor *pass=[MTLRenderPassDescriptor renderPassDescriptor];
    pass.colorAttachments[0].texture=self.scene;
    pass.colorAttachments[0].loadAction=MTLLoadActionDontCare;
    pass.colorAttachments[0].storeAction=MTLStoreActionStore;
    id<MTLRenderCommandEncoder> enc=[cmd renderCommandEncoderWithDescriptor:pass];
    [enc setRenderPipelineState:self.imagePass];
    [enc setFragmentBytes:&f length:sizeof f atIndex:0];
    [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    [enc endEncoding];
    pass.colorAttachments[0].texture=target;
    enc=[cmd renderCommandEncoderWithDescriptor:pass];
    [enc setRenderPipelineState:self.finish];
    [enc setFragmentBytes:&f length:sizeof f atIndex:0];
    [enc setFragmentTexture:self.scene atIndex:0];
    int chapter=MIN(5,MAX(0,(int)(t*.075)));
    [enc setFragmentTexture:self.titles[chapter] atIndex:1];
    [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    [enc endEncoding];
    return cmd;
}
- (void)mtkView:(MTKView *)view drawableSizeWillChange:(CGSize)size {}
- (void)drawInMTKView:(MTKView *)view {
    double t=position();
    if(t>=80.) {
        if(smoke) fprintf(stderr,"Presented %u frames in %.2fs. Audio cursor: %u.\n",
                          self.submitted,t,atomic_load(&playhead));
        [NSApp terminate:nil];
        return;
    }
    if(dispatch_semaphore_wait(self.frameSlots,DISPATCH_TIME_NOW)) return;
    id<CAMetalDrawable> drawable=view.currentDrawable;
    if(!drawable) { dispatch_semaphore_signal(self.frameSlots); return; }
    id<MTLCommandBuffer> cmd=[self encode:drawable.texture time:t];
    dispatch_semaphore_t slots=self.frameSlots;
    [cmd addCompletedHandler:^(id<MTLCommandBuffer> buffer) {
        if(buffer.error) fprintf(stderr,"GPU: %s\n",buffer.error.localizedDescription.UTF8String);
        dispatch_semaphore_signal(slots);
    }];
    [cmd presentDrawable:drawable];
    [cmd commit];
    self.submitted++;
}
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    self.window=[[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,1152,648)
                    styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable|NSWindowStyleMaskResizable
                    backing:NSBackingStoreBuffered defer:NO];
    self.window.title=@"Gunas da Ribeira do Porto";
    self.window.contentAspectRatio=NSMakeSize(16,9);
    self.window.contentMinSize=NSMakeSize(480,270);
    self.window.collectionBehavior=NSWindowCollectionBehaviorFullScreenPrimary;
    self.view=[[MTKView alloc] initWithFrame:self.window.contentView.bounds device:self.device];
    self.view.colorPixelFormat=MTLPixelFormatBGRA8Unorm;
    self.view.preferredFramesPerSecond=60;
    self.view.delegate=self;
    self.window.contentView=self.view;
    NSMenu *menubar=[NSMenu new],*menu=[NSMenu new];
    NSMenuItem *app=[NSMenuItem new];
    [menubar addItem:app]; app.submenu=menu; NSApp.mainMenu=menubar;
    [menu addItemWithTitle:@"Quit Gunas da Ribeira" action:@selector(terminate:) keyEquivalent:@"q"];
    [self.window center];
    [self.window makeKeyAndOrderFront:nil];
    if(!smoke) [NSApp activate];
    [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown handler:^NSEvent *(NSEvent *e) {
        if(e.modifierFlags&(NSEventModifierFlagCommand|NSEventModifierFlagOption|NSEventModifierFlagControl)) return e;
        unichar k=e.charactersIgnoringModifiers.length?[e.charactersIgnoringModifiers characterAtIndex:0]:0;
        if(e.keyCode==53) { [NSApp terminate:nil]; return nil; }
        if(k=='f'||k=='F') { if(!e.isARepeat) [self.window toggleFullScreen:nil]; return nil; }
        if(k==' ') {
            if(!e.isARepeat) { double t=position(); paused=!paused; seek(t); }
            return nil;
        }
        if(k>='1'&&k<='6') { seek((k-'1')*(40./3.)); return nil; }
        return e;
    }];
    wallStart=CACurrentMediaTime();
    if(!audio()) fprintf(stderr,"Audio output unavailable.\n");
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)app { return YES; }
- (void)applicationWillTerminate:(NSNotification *)note {
    if(output) { AudioOutputUnitStop(output); AudioComponentInstanceDispose(output); }
    free(music); music=NULL;
}
#ifdef INSPECT
- (BOOL)capture:(const char *)where {
    double shots[]={2.6,8.0,12.0,15.9,22.0,29.3,36.4,42.6,49.5,55.7,62.4,71.9,76.4};
    MTLTextureDescriptor *d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                      width:sceneW height:sceneH mipmapped:NO];
    d.storageMode=MTLStorageModeShared;
    d.usage=MTLTextureUsageRenderTarget;
    id<MTLTexture> tex=[self.device newTextureWithDescriptor:d];
    unsigned size=sceneW*sceneH*4;
    char *data=malloc(size);
    for(unsigned i=0;i<sizeof shots/sizeof *shots;i++) @autoreleasepool {
        id<MTLCommandBuffer> cb=[self encode:tex time:shots[i]];
        [cb commit]; [cb waitUntilCompleted];
        if(cb.error) { fprintf(stderr,"%s\n",cb.error.localizedDescription.UTF8String); free(data); return NO; }
        [tex getBytes:data bytesPerRow:sceneW*4 fromRegion:MTLRegionMake2D(0,0,sceneW,sceneH) mipmapLevel:0];
        char path[2048];
        snprintf(path,sizeof path,"%s/%04d.bgra",where,(int)(shots[i]*10+.5));
        FILE *fp=fopen(path,"wb");
        if(!fp) { free(data); return NO; }
        fwrite(data,1,size,fp); fclose(fp);
        fprintf(stderr,"%s %.1fms\n",path,(cb.GPUEndTime-cb.GPUStartTime)*1000.);
    }
    free(data);
    return YES;
}
#endif
@end

int main(int argc,const char *argv[]) {
    @autoreleasepool {
#ifdef INSPECT
        if(argc==3&&!strcmp(argv[1],"--audio")) {
            music=score();
            FILE *fp=fopen(argv[2],"wb");
            if(!music||!fp) return 1;
            fwrite(music,sizeof(float),sampleCount*2,fp); fclose(fp); free(music);
            return 0;
        }
#endif
        smoke=argc==2&&!strcmp(argv[1],"--smoke");
        if(argc>1&&!strcmp(argv[1],"--help")) {
            puts("Gunas da Ribeira do Porto\nF  Full screen    Space  Pause    1-6  Seek    Esc  Quit");
            return 0;
        }
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:smoke?NSApplicationActivationPolicyAccessory:NSApplicationActivationPolicyRegular];
        __attribute__((objc_precise_lifetime)) Demo *demo=[Demo new];
        if(![demo prepare]) return 1;
#ifdef INSPECT
        if(argc==3&&!strcmp(argv[1],"--capture")) return [demo capture:argv[2]]?0:1;
#endif
        music=score();
        NSApp.delegate=demo;
        [NSApp run];
    }
    return 0;
}
