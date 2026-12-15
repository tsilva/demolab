#import <Cocoa/Cocoa.h>
#import <Metal/Metal.h>
#import <MetalKit/MetalKit.h>
#import <AudioToolbox/AudioToolbox.h>
#include <zlib.h>
#include <stdio.h>
#include "synth.h"
#include "shader.h"
static id<MTLDevice> gpu;
static id<MTLCommandQueue> commands;
static id<MTLRenderPipelineState> pipeline;
static AudioQueueRef audioQueue;
static NSWindow *window;
static MTKView *view;
static double epoch,startAt,stopAfter,pausedAt,pauseTotal;
static BOOL paused,windowed,noAudio;
static int frameCount;
typedef struct {float width,height,time,pad;} Uniforms;
static void audioFill(void *data,AudioQueueRef queue,AudioQueueBufferRef buffer){synth(buffer->mAudioData,buffer->mAudioDataBytesCapacity/8);buffer->mAudioDataByteSize=buffer->mAudioDataBytesCapacity;AudioQueueEnqueueBuffer(queue,buffer,0,NULL);}
static BOOL startAudio(void){
 AudioStreamBasicDescription fmt={0};fmt.mSampleRate=RATE;fmt.mFormatID=kAudioFormatLinearPCM;fmt.mFormatFlags=kAudioFormatFlagIsFloat|kAudioFormatFlagIsPacked;fmt.mBytesPerPacket=8;fmt.mFramesPerPacket=1;fmt.mBytesPerFrame=8;fmt.mChannelsPerFrame=2;fmt.mBitsPerChannel=32;
 OSStatus status=AudioQueueNewOutput(&fmt,audioFill,NULL,NULL,NULL,0,&audioQueue);
 if(status){fprintf(stderr,"Audio output unavailable (%d).\n",(int)status);return NO;}
 synthInit(startAt);
 for(int i=0;i<3;i++){AudioQueueBufferRef b;status=AudioQueueAllocateBuffer(audioQueue,4096*8,&b);if(status)return NO;audioFill(NULL,audioQueue,b);}
 status=AudioQueueStart(audioQueue,NULL);return status==0;
}
static BOOL setupGPU(void){
 gpu=MTLCreateSystemDefaultDevice();if(!gpu){fprintf(stderr,"Metal is unavailable.\n");return NO;}
 unsigned long length=SHADER_SIZE;char *source=calloc(length+1,1);
 if(uncompress((Bytef*)source,&length,shader,sizeof shader)!=Z_OK){free(source);return NO;}
 NSError *err=nil;MTLCompileOptions *options=[MTLCompileOptions new];
 id<MTLLibrary> lib=[gpu newLibraryWithSource:[NSString stringWithUTF8String:source] options:options error:&err];free(source);
 if(!lib){fprintf(stderr,"Metal compilation failed: %s\n",err.localizedDescription.UTF8String);return NO;}
 MTLRenderPipelineDescriptor *desc=[MTLRenderPipelineDescriptor new];desc.vertexFunction=[lib newFunctionWithName:@"vertexMain"];desc.fragmentFunction=[lib newFunctionWithName:@"fragmentMain"];desc.colorAttachments[0].pixelFormat=MTLPixelFormatBGRA8Unorm;
 pipeline=[gpu newRenderPipelineStateWithDescriptor:desc error:&err];commands=[gpu newCommandQueue];
 if(!pipeline){fprintf(stderr,"Pipeline failed: %s\n",err.localizedDescription.UTF8String);return NO;}
 fprintf(stderr,"LACUNA | %s | ARM64 | 120 seconds\n",gpu.name.UTF8String);return YES;
}
static id<MTLCommandBuffer> render(id<MTLTexture> tex,MTLRenderPassDescriptor *pass,float t){
 Uniforms u={(float)tex.width,(float)tex.height,t,0};
 id<MTLCommandBuffer> cmd=[commands commandBuffer];id<MTLRenderCommandEncoder> enc=[cmd renderCommandEncoderWithDescriptor:pass];
 [enc setRenderPipelineState:pipeline];[enc setFragmentBytes:&u length:sizeof u atIndex:0];[enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];[enc endEncoding];return cmd;
}
static int exportFrame(float t,const char *path){
 MTLTextureDescriptor *d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:1280 height:720 mipmapped:NO];d.usage=MTLTextureUsageRenderTarget;d.storageMode=MTLStorageModeShared;
 id<MTLTexture> tex=[gpu newTextureWithDescriptor:d];MTLRenderPassDescriptor *pass=[MTLRenderPassDescriptor renderPassDescriptor];pass.colorAttachments[0].texture=tex;pass.colorAttachments[0].loadAction=MTLLoadActionDontCare;pass.colorAttachments[0].storeAction=MTLStoreActionStore;
 id<MTLCommandBuffer> cmd=render(tex,pass,t);[cmd commit];[cmd waitUntilCompleted];
 if(cmd.status==MTLCommandBufferStatusError){fprintf(stderr,"GPU error: %s\n",cmd.error.localizedDescription.UTF8String);return 1;}
 unsigned char *pixels=malloc(1280*720*4);[tex getBytes:pixels bytesPerRow:1280*4 fromRegion:MTLRegionMake2D(0,0,1280,720) mipmapLevel:0];
 for(int i=0;i<1280*720;i++){unsigned char b=pixels[i*4];pixels[i*4]=pixels[i*4+2];pixels[i*4+2]=b;}
 NSBitmapImageRep *bitmap=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:&pixels pixelsWide:1280 pixelsHigh:720 bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:1280*4 bitsPerPixel:32];
 BOOL ok=[[bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:[NSString stringWithUTF8String:path] atomically:YES];free(pixels);
 fprintf(stderr,"Frame %.2fs: %.2f ms GPU, %s\n",t,(cmd.GPUEndTime-cmd.GPUStartTime)*1000,ok?"saved":"FAILED");return ok?0:1;
}
@interface Demo : NSObject <NSApplicationDelegate,NSWindowDelegate,MTKViewDelegate>
@end
@implementation Demo
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication*)app{return NO;}
- (void)windowWillClose:(NSNotification*)n{if(n.object==window){fprintf(stderr,"Window closed.\n");[NSApp terminate:nil];}}
- (void)windowDidResize:(NSNotification*)n{NSSize s=view.bounds.size;double factor=fmin(1280./fmax(1.,s.width),720./fmax(1.,s.height));view.drawableSize=CGSizeMake(fmax(1.,round(s.width*factor)),fmax(1.,round(s.height*factor)));}
- (void)applicationWillTerminate:(NSNotification*)n{if(audioQueue){AudioQueueStop(audioQueue,true);AudioQueueDispose(audioQueue,true);}fprintf(stderr,"Completed: %d frames.\n",frameCount);}
- (void)mtkView:(MTKView*)v drawableSizeWillChange:(CGSize)s{}
- (void)drawInMTKView:(MTKView*)v{
 double elapsed=(paused?pausedAt:CACurrentMediaTime())-epoch-pauseTotal;double t=startAt+elapsed;
 if(t>=LENGTH||(stopAfter>0&&elapsed>=stopAfter)){[NSApp terminate:nil];return;}
 id<CAMetalDrawable> drawable=v.currentDrawable;MTLRenderPassDescriptor *pass=v.currentRenderPassDescriptor;if(!drawable||!pass)return;
 id<MTLCommandBuffer> cmd=render(drawable.texture,pass,t);[cmd presentDrawable:drawable];[cmd commit];frameCount++;
}
- (void)applicationDidFinishLaunching:(NSNotification*)notification{
 NSRect frame=NSMakeRect(0,0,1280,720);window=[[NSWindow alloc] initWithContentRect:frame styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable|NSWindowStyleMaskResizable backing:NSBackingStoreBuffered defer:NO];
 window.title=@"LACUNA | F fullscreen · Space pause · M mute · Esc quit";window.delegate=self;window.backgroundColor=NSColor.blackColor;window.collectionBehavior=NSWindowCollectionBehaviorFullScreenPrimary;window.minSize=NSMakeSize(640,360);
 view=[[MTKView alloc] initWithFrame:frame device:gpu];view.colorPixelFormat=MTLPixelFormatBGRA8Unorm;view.preferredFramesPerSecond=60;view.autoResizeDrawable=NO;view.drawableSize=CGSizeMake(1280,720);view.delegate=self;view.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;window.contentView=view;[window center];[window makeKeyAndOrderFront:nil];
 [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskKeyDown handler:^NSEvent*(NSEvent *e){
  NSString *key=e.charactersIgnoringModifiers.lowercaseString;
  if(e.keyCode==53||[key isEqual:@"q"]){fprintf(stderr,"Quit key.\n");[NSApp terminate:nil];return nil;}
  if([key isEqual:@"f"]){[window toggleFullScreen:nil];return nil;}
  if([key isEqual:@"m"]){muted=!muted;return nil;}
  if([key isEqual:@" "]){if(paused){pauseTotal+=CACurrentMediaTime()-pausedAt;paused=NO;if(audioQueue)AudioQueueStart(audioQueue,NULL);}else{pausedAt=CACurrentMediaTime();paused=YES;if(audioQueue)AudioQueuePause(audioQueue);}return nil;}
  return e;
 }];
 epoch=CACurrentMediaTime();if(!noAudio&&!startAudio())fprintf(stderr,"Continuing without audio.\n");
 NSTimer *deadline=[NSTimer timerWithTimeInterval:.1 repeats:YES block:^(NSTimer *timer){double elapsed=(paused?pausedAt:CACurrentMediaTime())-epoch-pauseTotal;if(startAt+elapsed>=LENGTH||(stopAfter>0&&elapsed>=stopAfter)){fprintf(stderr,"Timeline complete at %.2f seconds.\n",startAt+elapsed);[timer invalidate];[NSApp terminate:nil];}}];
 [[NSRunLoop mainRunLoop] addTimer:deadline forMode:NSRunLoopCommonModes];
 [NSApp activateIgnoringOtherApps:YES];if(!windowed)[window toggleFullScreen:nil];
}
@end
static int exportAudio(const char *path){
 FILE *file=fopen(path,"wb");if(!file)return 1;uint32_t frames=RATE*(uint32_t)LENGTH,bytes=frames*4,header[]={0x46464952,bytes+36,0x45564157,0x20746d66,16,0x20001,RATE,RATE*4,0x100004,0x61746164,bytes};fwrite(header,4,11,file);synthInit(0);float f[2048];int16_t pcm[2048];
 for(uint32_t n=0;n<frames;n+=1024){int count=MIN(1024,frames-n);synth(f,count);for(int i=0;i<count*2;i++)pcm[i]=(int16_t)(clampf(f[i],-1,1)*32767);fwrite(pcm,4,count,file);}int result=ferror(file);fclose(file);return result?1:0;
}
int main(int argc,const char **argv){@autoreleasepool{
 float capture=-1;const char *capturePath=NULL;
 for(int i=1;i<argc;i++){
  if(!strcmp(argv[i],"--windowed"))windowed=YES;
  else if(!strcmp(argv[i],"--mute"))noAudio=YES;
  else if(!strcmp(argv[i],"--start")&&i+1<argc)startAt=atof(argv[++i]);
  else if(!strcmp(argv[i],"--duration")&&i+1<argc)stopAfter=atof(argv[++i]);
  else if(!strcmp(argv[i],"--render")&&i+2<argc){capture=atof(argv[++i]);capturePath=argv[++i];}
  else if(!strcmp(argv[i],"--audio")&&i+1<argc)return exportAudio(argv[++i]);
  else{puts("LACUNA: a 120-second native ARM64 procedural demo.\nF fullscreen | Space pause | M mute | Escape quit\n--windowed --mute --start SECONDS --duration SECONDS\n--render SECONDS FRAME.png | --audio SCORE.wav");return 0;}
 }
 if(startAt<0||startAt>=LENGTH||!isfinite(startAt)||stopAfter<0||!isfinite(stopAfter)){fputs("Invalid time.\n",stderr);return 1;}
 if(!setupGPU())return 1;if(capturePath){if(capture<0||capture>=LENGTH||!isfinite(capture))return 1;return exportFrame(capture,capturePath);}
 [NSApplication sharedApplication];[NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];Demo *demo=[Demo new];NSApp.delegate=demo;[NSApp run];return 0;
}}
