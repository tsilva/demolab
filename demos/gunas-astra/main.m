#import <Cocoa/Cocoa.h>
#import <MetalKit/MetalKit.h>
#import <AudioToolbox/AudioToolbox.h>
#import <compression.h>
#include "score.h"
#include "sound.h"
#define W 1600
#define H 900
#define R 24000000
static id<MTLDevice> gpu;
static id<MTLCommandQueue> queue;
static id<MTLBuffer> mesh[2];
static id<MTLTexture> tex[4];
static id<MTLRenderPipelineState> scene,finish;
static id<MTLComputePipelineState> gen;
static id<MTLDepthStencilState> z;
static id<MTLLibrary> lib;
static double start;
#define BG MTLPixelFormatBGRA8Unorm
#define HDR MTLPixelFormatRGBA16Float
#define DEP MTLPixelFormatDepth32Float
#ifdef TEST
static NSError *err;
#define E &err
#define CHECK if(err)NSLog(@"%@",err)
#else
#define E nil
#define CHECK
#endif
static id makePipe(NSString*vs,NSString*fs,int last){
 MTLRenderPipelineDescriptor *d=[MTLRenderPipelineDescriptor new];
 d.vertexFunction=[lib newFunctionWithName:vs];
 d.fragmentFunction=[lib newFunctionWithName:fs];
 d.colorAttachments[0].pixelFormat=last?BG:HDR;
 if(!last)d.depthAttachmentPixelFormat=DEP;
 id p=[gpu newRenderPipelineStateWithDescriptor:d error:E]; CHECK;
 return p;
}
static void setup(){
 char src[200000]={};
 size_t nb=compression_decode_buffer((void*)src,sizeof(src),score_xz,sizeof(score_xz),0,COMPRESSION_LZMA);
 if(nb==0)exit(4);
 src[nb]=0;
 gpu=MTLCreateSystemDefaultDevice();
 queue=[gpu newCommandQueue];
 lib=[gpu newLibraryWithSource:[NSString stringWithUTF8String:src] options:nil error:E]; CHECK;
 if(!lib)exit(1);
 gen=[gpu newComputePipelineStateWithFunction:[lib newFunctionWithName:@"build"] error:E]; CHECK;
 scene=makePipe(@"vert",@"shade",0);finish=makePipe(@"page",@"printFilm",1);
 MTLDepthStencilDescriptor*d=[MTLDepthStencilDescriptor new];
 d.depthCompareFunction=MTLCompareFunctionLessEqual;
 d.depthWriteEnabled=YES;
 z=[gpu newDepthStencilStateWithDescriptor:d];
 for(int i=0;i<4;i++){
   int sc=i%2+1;
   MTLTextureDescriptor*desc=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:i<2?HDR:DEP width:W/sc height:H/sc mipmapped:i==0];
   desc.usage=MTLTextureUsageRenderTarget|MTLTextureUsageShaderRead;
   desc.storageMode=MTLStorageModePrivate;
   tex[i]=[gpu newTextureWithDescriptor:desc];
   if(i<2)mesh[i]=[gpu newBufferWithLength:i?R/4:R options:0];
 }
}
static void done(void*p){exit(0);}
static int fresh=1;
static void frame(id<MTLTexture> out,id<CAMetalDrawable> draw,float beat){
 id<MTLCommandBuffer> cb=[queue commandBuffer];
 id<MTLBlitCommandEncoder> bl=[cb blitCommandEncoder];
 for(int i=!fresh;i<=1;i++) [bl fillBuffer:mesh[i] range:NSMakeRange(0,16) value:0];
 [bl endEncoding];
 id<MTLComputeCommandEncoder> c=[cb computeCommandEncoder];
 [c setComputePipelineState:gen];
 for(int i=!fresh;i<=1;i++){
   [c setBuffer:mesh[i] offset:0 atIndex:0];
   float t=i?beat:-1;
   [c setBytes:&t length:4 atIndex:1];
   [c dispatchThreadgroups:MTLSizeMake(64,1,1) threadsPerThreadgroup:MTLSizeMake(32,1,1)];
 }
 [c endEncoding];fresh=0;
 for(int k=(beat>=96&&beat<128)?-1:1;k>=-1;k--){
   MTLRenderPassDescriptor *pass=[MTLRenderPassDescriptor renderPassDescriptor];
   MTLRenderPassColorAttachmentDescriptor *a=pass.colorAttachments[0];
   a.texture=k<0?out:tex[k];
   a.storeAction=MTLStoreActionStore;
   a.loadAction=MTLLoadActionDontCare;
   if(k>=0){
    pass.depthAttachment.texture=tex[k+2];
    pass.depthAttachment.loadAction=MTLLoadActionClear;
   }
   id<MTLRenderCommandEncoder> e=[cb renderCommandEncoderWithDescriptor:pass];
   [e setRenderPipelineState:k<0?finish:scene];
   [e setFragmentTexture:k==1?tex[0]:tex[k+1] atIndex:0];
   [e setFragmentBuffer:mesh[1] offset:0 atIndex:1];
   [e setVertexBuffer:mesh[1] offset:0 atIndex:1];
   [e setVertexBytes:&k length:4 atIndex:2];
   [e setVertexBuffer:mesh[0] offset:0 atIndex:0];
   if(k>=0)[e setDepthStencilState:z];
   [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
   if(k>=0)for(int i=0;i<2;i++){
     [e setVertexBuffer:mesh[i] offset:0 atIndex:0];
     [e drawPrimitives:MTLPrimitiveTypeTriangle indirectBuffer:mesh[i] indirectBufferOffset:0];
   }
   [e endEncoding];
   if(k==0){
      bl=[cb blitCommandEncoder];[bl generateMipmapsForTexture:tex[0]];[bl endEncoding];
   }
 }
 if(draw)[cb presentDrawable:draw];
 [cb commit];
#ifdef TEST
 [cb waitUntilCompleted];
 if(cb.error)NSLog(@"%@",cb.error);
 fprintf(stderr,"%.2f ms  ",(cb.GPUEndTime-cb.GPUStartTime)*1000);
 for(int i=0;i<2;i++)fprintf(stderr,"%d ",*(int*)mesh[i].contents);
 fprintf(stderr,"\n");
 static char data[W*H*4];
 [out getBytes:data bytesPerRow:W*4 fromRegion:MTLRegionMake2D(0,0,W,H) mipmapLevel:0];
 char path[80];sprintf(path,"f%06.2f.bgra",beat);
 FILE*f=fopen(path,"wb");fwrite(data,sizeof(data),1,f);fclose(f);
#else
 if(!start)[cb waitUntilCompleted];
#endif
}
#ifndef TEST
@interface Show:MTKView
@end
@implementation Show
-(BOOL)acceptsFirstResponder{return YES;}
-(void)keyDown:(NSEvent*)e{
 if(e.keyCode==3)[self.window toggleFullScreen:nil];
 if(e.keyCode==53||e.keyCode==12)exit(0);
}
-(void)drawRect:(NSRect)r{
 @autoreleasepool{
 id<CAMetalDrawable>d=self.currentDrawable;
 if(!d)return;
 float beat=start?fmax(0,(CACurrentMediaTime()-start-.040)*2.4):0;
 if(beat>=192)exit(0);
 frame(d.texture,d,beat);
 if(!start){play();start=CACurrentMediaTime();dispatch_after_f(dispatch_time(DISPATCH_TIME_NOW,81000000000LL),dispatch_get_main_queue(),0,done);}
 }
}
@end
#endif
int main(int argc,char**argv){
 @autoreleasepool{
 setup();
#ifdef TEST
 MTLTextureDescriptor *d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:BG width:W height:H mipmapped:NO];
 d.usage=MTLTextureUsageRenderTarget;
 id t=[gpu newTextureWithDescriptor:d];
 for(int i=1;i<argc;i++)@autoreleasepool{frame(t,nil,atof(argv[i]));}
#else
 music();
 [NSApplication sharedApplication];
 [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
 NSRect r=NSMakeRect(0,0,1152,648);
 NSWindow*w=[[NSWindow alloc]initWithContentRect:r styleMask:15 backing:2 defer:NO];
 Show*v=[[Show alloc]initWithFrame:r device:gpu];
 v.layer.contentsGravity=kCAGravityResizeAspect;v.autoResizeDrawable=NO;v.drawableSize=NSMakeSize(W,H);
 w.contentView=v;
 [w makeFirstResponder:v];
 w.contentAspectRatio=r.size;
 w.title=@"Gunas da Ribeira do Porto, Portugal";
 [[NSNotificationCenter defaultCenter] addObserverForName:NSWindowWillCloseNotification object:w queue:nil usingBlock:^(NSNotification*n){exit(0);}];
 w.releasedWhenClosed=NO;w.collectionBehavior=NSWindowCollectionBehaviorFullScreenPrimary;[w center];[w makeKeyAndOrderFront:nil];
 [NSApp activateIgnoringOtherApps:YES];
 [NSApp run];
#endif
 }}
