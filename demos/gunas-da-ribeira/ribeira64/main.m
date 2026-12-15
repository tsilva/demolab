#import <Cocoa/Cocoa.h>
#import <MetalKit/MetalKit.h>
#import <CoreText/CoreText.h>
#import <AudioToolbox/AudioToolbox.h>
#import <QuartzCore/QuartzCore.h>
#include <stdatomic.h>
#include <zlib.h>
#include "shader.h"

#define RATE 44100
#define LENGTH (256.0*60.0/140.0)
static double epoch, pausedAt;
static BOOL paused=NO, finished=NO;
static atomic_bool muted;
static atomic_int callbacks;
static double maxCallbackTime;
static unsigned renderedFrames;
static AudioQueueRef audio;
static unsigned long long sampleCursor;
static float lowL,lowR;
static id<MTLDevice> device;
static id<MTLCommandQueue> queue;
static id<MTLRenderPipelineState> pipeline;
static id<MTLTexture> letters;
static double fixedTime=-1;

static float frac(float x){return x-floorf(x);}
static float rnd(unsigned x){x^=x>>16;x*=0x7feb352d;x^=x>>15;x*=0x846ca68b;x^=x>>16;return (x&65535)/32768.f-1;}
static float osc(double p){return sin(p*6.28318530718);}
static float soft(float x){return x/(1+fabsf(x));}
static void synth(float *out,int frames){
    const int bassnotes[16]={0,0,12,0,7,0,10,7,0,0,15,12,10,7,3,7};
    const int leadnotes[16]={24,19,15,12,19,15,10,7,24,22,19,15,22,19,15,10};
    const int chords[4]={0,3,-2,5};
    for(int i=0;i<frames;i++,sampleCursor++){
        double t=(double)sampleCursor/RATE;
        float beat=t*140/60,step=beat*4,ph=frac(step),bp=frac(beat);
        int tick=(int)step,bar=(int)(beat/4),section=bar/8;
        int root=chords[(bar/4)%4];
        float env=expf(-bp*11);
        float kick=osc(47*t-5.8*exp(-bp*22))*env;
        kick+=rnd((unsigned)sampleCursor)*expf(-bp*180)*.18;
        float snp=frac(beat*.5+.5)*2;
        float sn=expf(-snp*17)*(rnd((unsigned)sampleCursor)*.53+osc(t*183)*.3);
        float hatenv=expf(-frac(beat*2)*50);
        float hn=rnd((unsigned)sampleCursor+8761);
        float hats=(hn-rnd((unsigned)sampleCursor+8760))*.095*hatenv;
        hats+=rnd((unsigned)sampleCursor+3388)*expf(-ph*42)*.024*((tick%4==3)?1:.3);
        float f=55*powf(2,(root+bassnotes[tick%16])/12.f);
        float saw=0;
        // Band-limited additive acid bass, with a moving resonant harmonic.
        float cut=2.0+12*expf(-ph*5)+6*(.5+.5*osc(t*.045));
        for(int h=1;h<=12;h++) saw+=osc(t*f*h)*expf(-h/cut)/h;
        float bass=soft(saw*2.3)*expf(-ph*2)*fminf(1,ph*65)*(.30+.7*(1-env));
        float lf=110*powf(2,(root+leadnotes[(tick/2)%16])/12.f);
        float lp=frac(beat*2);
        float pluck=(osc(t*lf)+.35*osc(t*lf*2.003)+.16*osc(t*lf*3.998))*expf(-lp*6)*fminf(1,lp*80)*.12;
        float echo=(osc((t-.2142857)*lf*.5)+osc((t-.4285714)*lf*1.002))*expf(-frac(beat*2+.57)*6)*.035;
        float pad=0;
        for(int k=0;k<3;k++){
            int sem=k==0?0:(k==1?7:15);
            float pf=110*powf(2,(root+sem)/12.f);
            pad+=(osc(t*pf*.999)+osc(t*pf*1.001))* .025;
        }
        float intro=fminf(1,t/7),build=fminf(1,fmaxf(0,(beat-16)/16));
        float drums=(t<13.714? .18:1);
        if(t>=54.857&&t<61.714)drums=.18;
        if(t>=96)drums*=fmaxf(0,(109.714-t)/13.714);
        float acid=(section>=1&&section<7)?1:.25;
        float riser=0;
        if((bar%8)==7)riser=hn*.055*powf(frac(beat/4),2)*(.4+.6*osc(t*1100));
        float body=(kick*.65+sn*.43+hats)*drums+bass*.24*acid*build+pad*(.5+.5*(1-env))+riser;
        float melody=(t>27.428?1:.2)*intro;
        float fade=intro*fminf(1,fmaxf(0,(LENGTH-t)/3));
        float left=body+(pluck+echo)*melody;
        float right=body+(pluck*.72-echo*.7)*melody;
        // One-pole DC rejection and bounded output.
        lowL+=.001f*(left-lowL);lowR+=.001f*(right-lowR);
        out[i*2]=soft((left-lowL)*1.4)*fade*(muted?0:1);
        out[i*2+1]=soft((right-lowR)*1.4)*fade*(muted?0:1);
    }
}
static void callback(void *ctx,AudioQueueRef q,AudioQueueBufferRef b){
    double begin=CACurrentMediaTime();
    synth(b->mAudioData,b->mAudioDataBytesCapacity/(sizeof(float)*2));
    maxCallbackTime=fmax(maxCallbackTime,CACurrentMediaTime()-begin);
    atomic_fetch_add(&callbacks,1);
    b->mAudioDataByteSize=b->mAudioDataBytesCapacity;
    AudioQueueEnqueueBuffer(q,b,0,NULL);
}
static BOOL startAudio(void){
    AudioStreamBasicDescription fmt={RATE,kAudioFormatLinearPCM,kAudioFormatFlagIsFloat|kAudioFormatFlagIsPacked,8,1,8,2,32,0};
    if(AudioQueueNewOutput(&fmt,callback,NULL,NULL,NULL,0,&audio))return NO;
    for(int i=0;i<3;i++){AudioQueueBufferRef b;AudioQueueAllocateBuffer(audio,1024*8,&b);callback(NULL,audio,b);}
    return AudioQueueStart(audio,NULL)==0;
}
static void makeLetters(void){
    const char *lines[]={"GUNAS DA","RIBEIRA","PORTO / PORTUGAL","01  O DOURO NÃO DORME","02  FATO DE TREINO. ALMA DE OURO.","03  A PONTE É NOSSA","41.1406° N   8.6131° W  /  140 BPM","FEITO DE LUZ. AÇO. E ATITUDE."};
    size_t w=2048,h=1024;
    unsigned char *pixels=calloc(w*h,4);
    CGColorSpaceRef cs=CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx=CGBitmapContextCreate(pixels,w,h,8,w*4,cs,kCGImageAlphaPremultipliedLast|kCGBitmapByteOrder32Big);
    CGContextSetRGBFillColor(ctx,1,1,1,1);
    CGContextSetTextMatrix(ctx,CGAffineTransformIdentity);
    for(int i=0;i<8;i++){
        CTFontRef font=CTFontCreateWithName((CFStringRef)(i<2?@"HelveticaNeue-CondensedBlack":@"Menlo-Bold"),i<2?124:72,NULL);
        NSString *str=[NSString stringWithUTF8String:lines[i]];
        NSDictionary *attrs=@{(id)kCTFontAttributeName:(id)font,(id)kCTForegroundColorFromContextAttributeName:@YES};
        CTLineRef line=CTLineCreateWithAttributedString((CFAttributedStringRef)[[[NSAttributedString alloc] initWithString:str attributes:attrs] autorelease]);
        CGRect bounds=CTLineGetBoundsWithOptions(line,kCTLineBoundsUseGlyphPathBounds);
        float scale=(w-8)/bounds.size.width;
        // All rows fill the same width, with actual glyph bounds centered vertically.
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx,4-bounds.origin.x*scale,h-(i+1)*128+18);
        CGContextScaleCTM(ctx,scale,MIN(1.0,92/bounds.size.height));
        CGContextSetTextPosition(ctx,0,-bounds.origin.y);
        CTLineDraw(line,ctx);
        CGContextRestoreGState(ctx);CFRelease(line);CFRelease(font);
    }
    MTLTextureDescriptor *d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA8Unorm width:w height:h mipmapped:NO];
    letters=[device newTextureWithDescriptor:d];
    [letters replaceRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0 withBytes:pixels bytesPerRow:w*4];
    CGContextRelease(ctx);CGColorSpaceRelease(cs);free(pixels);
}
static BOOL setup(void){
    device=MTLCreateSystemDefaultDevice();
    if(!device){fprintf(stderr,"Metal is unavailable.\n");return NO;}
    queue=[device newCommandQueue];
    uLongf len=SHADER_SIZE;char *src=calloc(len+1,1);
    if(uncompress((Bytef*)src,&len,shader,sizeof(shader))!=Z_OK){free(src);return NO;}
    NSError *err=nil;
    MTLCompileOptions *opts=[[[MTLCompileOptions alloc] init] autorelease];
    opts.fastMathEnabled=YES;
    id<MTLLibrary> lib=[device newLibraryWithSource:[NSString stringWithUTF8String:src] options:opts error:&err];
    free(src);
    if(!lib){fprintf(stderr,"Shader: %s\n",err.description.UTF8String);return NO;}
    MTLRenderPipelineDescriptor *pd=[[[MTLRenderPipelineDescriptor alloc] init] autorelease];
    pd.vertexFunction=[lib newFunctionWithName:@"vs"];pd.fragmentFunction=[lib newFunctionWithName:@"fs"];
    pd.colorAttachments[0].pixelFormat=MTLPixelFormatBGRA8Unorm;
    pipeline=[device newRenderPipelineStateWithDescriptor:pd error:&err];
    [pd.vertexFunction release];[pd.fragmentFunction release];[lib release];
    if(!pipeline){fprintf(stderr,"Pipeline: %s\n",err.description.UTF8String);return NO;}
    makeLetters();return YES;
}
typedef struct {float width,height,time,pad;} Uniforms;
static id<MTLCommandBuffer> render(id<MTLTexture> target,float t,id<CAMetalDrawable> drawable){
    id<MTLCommandBuffer> cb=[queue commandBuffer];
    MTLRenderPassDescriptor *pass=[MTLRenderPassDescriptor renderPassDescriptor];
    pass.colorAttachments[0].texture=target;
    pass.colorAttachments[0].loadAction=MTLLoadActionDontCare;
    pass.colorAttachments[0].storeAction=MTLStoreActionStore;
    id<MTLRenderCommandEncoder> enc=[cb renderCommandEncoderWithDescriptor:pass];
    [enc setRenderPipelineState:pipeline];
    Uniforms u={(float)target.width,(float)target.height,t,0};
    [enc setFragmentBytes:&u length:sizeof(u) atIndex:0];[enc setFragmentTexture:letters atIndex:0];
    [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];[enc endEncoding];
    if(drawable)[cb presentDrawable:drawable];
    [cb commit];return cb;
}
@interface Demo:MTKView<MTKViewDelegate,NSWindowDelegate>
@end
@implementation Demo
-(BOOL)acceptsFirstResponder{return YES;}
-(void)keyDown:(NSEvent*)e{
    NSString *s=e.charactersIgnoringModifiers.lowercaseString;
    if(e.keyCode==53||[s isEqualToString:@"q"]){[NSApp terminate:nil];}
    else if([s isEqualToString:@"f"]){[self.window toggleFullScreen:nil];}
    else if([s isEqualToString:@"m"]){muted=!muted;}
    else if([s isEqualToString:@" "]){
        if(paused){epoch+=CACurrentMediaTime()-pausedAt;if(audio)AudioQueueStart(audio,NULL);}
        else{pausedAt=CACurrentMediaTime();if(audio)AudioQueuePause(audio);}
        paused=!paused;
    }else if([s isEqualToString:@"r"]){
        if(audio){AudioQueueStop(audio,true);AudioQueueDispose(audio,true);}sampleCursor=0;lowL=lowR=0;
        paused=NO;finished=NO;startAudio();epoch=CACurrentMediaTime();
    }
}
-(void)mouseDown:(NSEvent*)e{if(e.clickCount==2)[self.window toggleFullScreen:nil];}
-(void)drawInMTKView:(MTKView*)v{
    double t=fixedTime>=0?fixedTime:(paused?pausedAt:CACurrentMediaTime())-epoch;
    if(t>LENGTH){if(!finished){if(audio)AudioQueueStop(audio,false);finished=YES;}return;}
    id<CAMetalDrawable> d=v.currentDrawable;if(d){render(d.texture,t,d);renderedFrames++;}
}
-(void)mtkView:(MTKView*)v drawableSizeWillChange:(CGSize)s{}
-(void)windowWillClose:(NSNotification*)n{[NSApp terminate:nil];}
-(void)setFrameSize:(NSSize)s{
    [super setFrameSize:s];
    float k=MIN(1.0,1440.0/MAX(1,s.width));
    self.drawableSize=CGSizeMake(s.width*k,s.height*k);
}
@end
static int imageOutput(float t,const char *path,int bench){
    const int w=1280,h=800;
    MTLTextureDescriptor *d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:w height:h mipmapped:NO];
    d.usage=MTLTextureUsageRenderTarget|MTLTextureUsageShaderRead;d.storageMode=MTLStorageModeShared;
    id<MTLTexture> target=[device newTextureWithDescriptor:d];
    double start=CACurrentMediaTime(),gpu=0;
    for(int i=0;i<MAX(bench,1);i++){
        id<MTLCommandBuffer> cb=render(target,t+(bench?i/60.f:0),nil);[cb waitUntilCompleted];
        if(cb.status==MTLCommandBufferStatusError){fprintf(stderr,"GPU: %s\n",cb.error.description.UTF8String);return 1;}
        gpu+=cb.GPUEndTime-cb.GPUStartTime;
    }
    if(bench){printf("%d frames: %.2f ms/frame GPU; %.1f FPS end-to-end at 1280x800\n",bench,gpu*1000/bench,bench/(CACurrentMediaTime()-start));return 0;}
    NSBitmapImageRep *im=[[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:w pixelsHigh:h bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:w*4 bitsPerPixel:32] autorelease];
    unsigned char *px=im.bitmapData;
    [target getBytes:px bytesPerRow:w*4 fromRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0];
    for(int i=0;i<w*h;i++){unsigned char r=px[i*4];px[i*4]=px[i*4+2];px[i*4+2]=r;}
    BOOL ok=[[im representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:[NSString stringWithUTF8String:path] atomically:YES];
    [target release];return !ok;
}
static int audioOutput(const char *path){
    FILE *f=fopen(path,"wb");if(!f)return 1;
    unsigned frames=(unsigned)(LENGTH*RATE),bytes=frames*4;
    fwrite("RIFF",1,4,f);unsigned n=bytes+36;fwrite(&n,4,1,f);fwrite("WAVEfmt ",1,8,f);n=16;fwrite(&n,4,1,f);
    unsigned short s=1;fwrite(&s,2,1,f);s=2;fwrite(&s,2,1,f);n=RATE;fwrite(&n,4,1,f);n=RATE*4;fwrite(&n,4,1,f);s=4;fwrite(&s,2,1,f);s=16;fwrite(&s,2,1,f);fwrite("data",1,4,f);fwrite(&bytes,4,1,f);
    float buffer[2048];short pcm[2048];sampleCursor=0;
    for(unsigned i=0;i<frames;){unsigned count=MIN(1024,frames-i);synth(buffer,count);for(unsigned j=0;j<count*2;j++)pcm[j]=buffer[j]*30000;fwrite(pcm,4,count,f);i+=count;}
    fclose(f);return 0;
}
int main(int argc,const char **argv){
    NSAutoreleasePool *pool=[[NSAutoreleasePool alloc] init];
    if(argc>2&&!strcmp(argv[1],"--wav"))return audioOutput(argv[2]);
    if(!setup())return 1;
    if(argc>3&&!strcmp(argv[1],"--render"))return imageOutput(atof(argv[2]),argv[3],0);
    if(argc>2&&!strcmp(argv[1],"--bench"))return imageOutput(atof(argv[2]),NULL,60);
    if(argc>2&&!strcmp(argv[1],"--at"))fixedTime=atof(argv[2]);
    BOOL test=argc>1&&!strcmp(argv[1],"--test");
    [NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    NSMenu *menu=[[[NSMenu alloc] init] autorelease],*app=[[[NSMenu alloc] init] autorelease];
    NSMenuItem *root=[[[NSMenuItem alloc] init] autorelease];[root setSubmenu:app];[menu addItem:root];
    [app addItemWithTitle:@"Quit Ribeira64" action:@selector(terminate:) keyEquivalent:@"q"];[NSApp setMainMenu:menu];
    NSRect rect=NSMakeRect(0,0,1280,800);
    NSWindow *win=[[NSWindow alloc] initWithContentRect:rect styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable|NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
    win.title=@"GUNAS DA RIBEIRA  /  PORTO  /  64K";win.backgroundColor=NSColor.blackColor;win.minSize=NSMakeSize(640,400);
    Demo *view=[[Demo alloc] initWithFrame:rect device:device];
    view.autoResizeDrawable=NO;view.drawableSize=CGSizeMake(1280,800);view.colorPixelFormat=MTLPixelFormatBGRA8Unorm;
    view.preferredFramesPerSecond=60;view.delegate=view;view.framebufferOnly=YES;
    win.contentView=view;win.delegate=view;[win center];
    if(test)[win orderBack:nil];else{[win makeKeyAndOrderFront:nil];[NSApp activateIgnoringOtherApps:YES];}
    [win makeFirstResponder:view];
    if(fixedTime<0&&!startAudio())fprintf(stderr,"Audio unavailable; continuing with visuals.\n");
    epoch=CACurrentMediaTime();
    __block int testResult=0;
    if(test){
        void (^key)(NSString*)=^(NSString *s){
            NSEvent *e=[NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:win.windowNumber context:nil characters:s charactersIgnoringModifiers:s isARepeat:NO keyCode:0];
            [view keyDown:e];
        };
        [NSTimer scheduledTimerWithTimeInterval:.7 repeats:NO block:^(NSTimer *timer){
            key(@" ");if(!paused)testResult=1;key(@"m");if(!muted)testResult=1;
        }];
        [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:NO block:^(NSTimer *timer){
            key(@" ");if(paused)testResult=1;key(@"m");if(muted)testResult=1;
        }];
        [NSTimer scheduledTimerWithTimeInterval:1.4 repeats:NO block:^(NSTimer *timer){
            key(@"r");if(paused||finished)testResult=1;
        }];
        [NSTimer scheduledTimerWithTimeInterval:2.5 repeats:NO block:^(NSTimer *timer){
            if(!audio||atomic_load(&callbacks)<8||renderedFrames<8)testResult=1;
            printf("Native window / Metal / audio / pause / mute / restart: %s (%u frames, %d audio buffers)\n",testResult?"FAIL":"PASS",renderedFrames,atomic_load(&callbacks));
            fflush(stdout);
            [NSApp stop:nil];
            [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint modifierFlags:0 timestamp:0 windowNumber:0 context:nil subtype:0 data1:0 data2:0] atStart:YES];
        }];
    }
    [NSApp run];
    if(audio){AudioQueueStop(audio,true);AudioQueueDispose(audio,true);}
    if(test)printf("Maximum 1024-frame synthesis callback: %.2f ms (23.22 ms budget)\n",maxCallbackTime*1000);
    [view release];[win release];[pool drain];return testResult;
}
