#import <Cocoa/Cocoa.h>
#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>
#import <QuartzCore/CATransaction.h>
#import <AudioToolbox/AudioToolbox.h>
#include <stdatomic.h>
#include <zlib.h>
#include "blob.h"
#include "score.h"
#define N 1024
static _Atomic int cursor;
static void play(void *ctx,AudioQueueRef queue,AudioQueueBufferRef buf){
    (void)ctx;
    int i=atomic_fetch_add(&cursor,N);
    buf->mAudioDataByteSize=N*8;
    memcpy(buf->mAudioData,mix+2*MIN(i,SAMPLES),N*8);
    AudioQueueEnqueueBuffer(queue,buf,0,NULL);
}
static id<MTLDevice> gpu;
static id<MTLCommandQueue> cq;
static id<MTLComputePipelineState> world,down,film;
static id<MTLTexture> tex[7];
static id<MTLComputePipelineState> pipeline(id<MTLLibrary> lib,NSString *name){
    NSError *err=nil;
    id<MTLFunction> f=[lib newFunctionWithName:name];
    id<MTLComputePipelineState> p=[gpu newComputePipelineStateWithFunction:f error:&err];
    if(!p){NSLog(@"%@",err);exit(1);}
    [f release]; return p;
}
static id<MTLTexture> surface(int w,int h,BOOL out){
    MTLTextureDescriptor *d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:out?MTLPixelFormatBGRA8Unorm:MTLPixelFormatRGBA16Float width:w height:h mipmapped:NO];
    d.usage=MTLTextureUsageShaderRead|MTLTextureUsageShaderWrite;
    d.storageMode=out?MTLStorageModeShared:MTLStorageModePrivate;
    return [gpu newTextureWithDescriptor:d];
}
static void setup(int w){
    gpu=MTLCreateSystemDefaultDevice();
    cq=[gpu newCommandQueue];
    uLongf len=128*1024;
    char *source=calloc(len+1,1);
    if(uncompress((Bytef*)source,&len,code,sizeof(code)))exit(1);
    NSError *err=nil;
    id<MTLLibrary> lib=[gpu newLibraryWithSource:[NSString stringWithUTF8String:source] options:nil error:&err];
    free(source);
    if(!lib){NSLog(@"%@",err);exit(1);}
    world=pipeline(lib,@"scene"); down=pipeline(lib,@"reduceHDR"); film=pipeline(lib,@"finish");
    [lib release];
    for(int i=0;i<7;i++)tex[i]=surface(w>>i,(w/2)>>i,NO);
}
static id<MTLCommandBuffer> draw(id<MTLTexture> output,id<CAMetalDrawable> drawable,float b){
    id<MTLCommandBuffer> c=[cq commandBuffer];
    id<MTLComputeCommandEncoder> e=[c computeCommandEncoder];
    [e setBytes:&b length:4 atIndex:0];
    for(int i=0;i<=7;i++){
        id<MTLTexture> dest=i==7?output:tex[i];
        [e setComputePipelineState:i==0?world:i==7?film:down];
        [e setTexture:dest atIndex:0];
        if(i==7)[e setTextures:tex withRange:NSMakeRange(1,7)];
        else if(i)[e setTexture:tex[i-1] atIndex:1];
        [e dispatchThreads:MTLSizeMake(dest.width,dest.height,1) threadsPerThreadgroup:MTLSizeMake(8,8,1)];
        if(i<7)[e memoryBarrierWithScope:MTLBarrierScopeTextures];
    }
    [e endEncoding]; if(drawable)[c presentDrawable:drawable]; [c commit]; return c;
}
@interface Stage:NSWindow
@end
@implementation Stage
-(BOOL)canBecomeKeyWindow{return YES;}
@end
int main(int argc,char **argv){@autoreleasepool{
#ifdef TEST
    if(argc>1){
        if(!strcmp(argv[1],"sound")){
            compose(); fwrite(mix,8,SAMPLES,stdout);return 0;
        }
        int w=atoi(argv[1]);setup(w);
        id<MTLTexture> output=surface(w,w/2,YES);
        uint8_t *pixels=malloc(w*w*2);
        for(int i=2;i<argc;i++)@autoreleasepool{
            id<MTLCommandBuffer> c=draw(output,nil,atof(argv[i]));
            [c waitUntilCompleted];
            if(c.error){NSLog(@"%@",c.error);return 1;}
            fprintf(stderr,"%s %.2fms\n",argv[i],(c.GPUEndTime-c.GPUStartTime)*1000);
            [output getBytes:pixels bytesPerRow:w*4 fromRegion:MTLRegionMake2D(0,0,w,w/2) mipmapLevel:0];
            fwrite(pixels,1,w*w*2,stdout);
        }
        return 0;
    }
#endif
    BOOL check=argc==2&&!strcmp(argv[1],"--check");
    NSApplication *app=[NSApplication sharedApplication];
    [app setActivationPolicy:check?NSApplicationActivationPolicyAccessory:NSApplicationActivationPolicyRegular];
    [app finishLaunching];
    setup(1536);
    compose();
    AudioStreamBasicDescription fmt={RATE,kAudioFormatLinearPCM,kAudioFormatFlagIsFloat|kAudioFormatFlagIsPacked,8,1,8,2,32,0};
    AudioQueueRef queue=NULL;
    if(!AudioQueueNewOutput(&fmt,play,NULL,NULL,NULL,0,&queue)){
        for(int i=0;i<3;i++){AudioQueueBufferRef buf;
            if(AudioQueueAllocateBuffer(queue,N*8,&buf)){AudioQueueDispose(queue,true);queue=NULL;break;}
            play(NULL,queue,buf);
        }
    }
    NSRect rect=[NSScreen mainScreen].frame;
    Stage *window=[[Stage alloc]initWithContentRect:rect styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    window.backgroundColor=[NSColor blackColor];
    window.hidesOnDeactivate=YES;
    if(check){window.alphaValue=0.;window.ignoresMouseEvents=YES;}
    else window.level=NSMainMenuWindowLevel+1;
    CAMetalLayer *layer=[CAMetalLayer layer];
    layer.device=gpu;layer.framebufferOnly=NO;
    layer.pixelFormat=MTLPixelFormatBGRA8Unorm;
    layer.maximumDrawableCount=2;
    window.contentView.layer=layer;
    window.contentView.wantsLayer=YES;
    layer.drawableSize=CGSizeMake(1920,round(1920*rect.size.height/rect.size.width));
    if(check){
        if(!queue||AudioQueueSetParameter(queue,kAudioQueueParam_Volume,0))return 2;
        [window orderBack:nil];
    }else{
    app.presentationOptions=NSApplicationPresentationAutoHideMenuBar|NSApplicationPresentationAutoHideDock;
    [window makeKeyAndOrderFront:nil];
    [app activateIgnoringOtherApps:YES];
    [NSCursor hide];
    }
    [app updateWindows];
    [CATransaction flush];
    int frames=0;
    BOOL done=NO,paused=NO;
    int prevCursor=cursor;
    double stagnant=0;
    double start=CACurrentMediaTime(),last=start,t=0;
    if(queue&&AudioQueueStart(queue,NULL)){AudioQueueDispose(queue,true);queue=NULL;}
    while(!done)@autoreleasepool{
        NSEvent *event;
        while((event=[app nextEventMatchingMask:NSEventMaskAny untilDate:[NSDate distantPast] inMode:NSDefaultRunLoopMode dequeue:YES])){
            if(event.type==NSEventTypeKeyDown){
                int k=event.keyCode;
                if(k==53||k==12)done=YES;
                if(event.isARepeat)continue;
                if(k==49){
                    paused=!paused;
                    if(queue){if(paused)AudioQueuePause(queue);else AudioQueueStart(queue,NULL);}
                }
                if(k==15||k==123||k==124){
                    t=k==15?0:fmin(105,fmax(0,15*(floor(t/15)+(k==123?-1:1))));
                    cursor=lround(t*RATE);
                }
            }else [app sendEvent:event];
        }
        if(done)break;
        double now=CACurrentMediaTime();
        if(!paused){
            t+=now-last;
            if(queue){
                int sample=cursor;
                stagnant=sample!=prevCursor?0:stagnant+now-last;
                prevCursor=sample;
                double audio=fmax(0,(sample-2.5*N)/RATE);
                if(stagnant<.15)t+=fmax(-.003,fmin(.003,.084*(audio-t)));
            }
        }
        last=now;
        if(t>=120)break;
        id<CAMetalDrawable> frame=[layer nextDrawable];
        if(frame){
            float beat=check?((frames*13)%256)+.25f:t*(128./60.);
            id<MTLCommandBuffer> cb=draw(frame.texture,frame,beat);
            if(check){
                [cb waitUntilCompleted];
                if(cb.error){NSLog(@"%@",cb.error);return 3;}
            }
            frames++;
        }
        [CATransaction flush];
        if(check&&(frames>=96||now-start>5.))done=YES;
        if(paused||!frame)[NSThread sleepForTimeInterval:0.03];
    }
    if(!check)[NSCursor unhide];
    [window orderOut:nil];
    if(queue)AudioQueueDispose(queue,true);
    if(check){
        fprintf(stderr,"%d Metal frames, %d audio samples queued\n",frames,cursor);
        if(frames!=96||cursor<=3*N)return 4;
    }
    return 0;
}}
