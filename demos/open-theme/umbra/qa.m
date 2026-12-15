#define QA
#import "intro.m"
int main(int argc,char **argv){@autoreleasepool{
    id<MTLDevice> device=MTLCreateSystemDefaultDevice();
    id pipe=makePipeline(device);if(!pipe)return 1;
    id<MTLCommandQueue> queue=[device newCommandQueue];
    int w=1440,h=800;
    MTLTextureDescriptor *desc=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:w height:h mipmapped:NO];
    desc.storageMode=MTLStorageModeShared;desc.usage=MTLTextureUsageRenderTarget;
    id<MTLTexture> tex=[device newTextureWithDescriptor:desc];
    MTLRenderPassDescriptor *pass=[MTLRenderPassDescriptor renderPassDescriptor];
    pass.colorAttachments[0].texture=tex;pass.colorAttachments[0].loadAction=MTLLoadActionDontCare;
    pass.colorAttachments[0].storeAction=MTLStoreActionStore;
    uint8_t *pixels=malloc(w*h*4);
    for(int i=1;i<argc;i++){@autoreleasepool{
        float beat=atof(argv[i]);
        id<MTLCommandBuffer> cmd=[queue commandBuffer];
        drawScene(cmd,pipe,pass,(Frame){w,h,beat*60./116.,0});
        [cmd commit];[cmd waitUntilCompleted];if(cmd.error){NSLog(@"%@",cmd.error);return 2;}
        fprintf(stderr,"beat %.1f  GPU %.2f ms\n",beat,1000*(cmd.GPUEndTime-cmd.GPUStartTime));
        [tex getBytes:pixels bytesPerRow:w*4 fromRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0];
        char path[80];snprintf(path,sizeof(path),"frame-%s.ppm",argv[i]);FILE *f=fopen(path,"wb");fprintf(f,"P6\n%d %d\n255\n",w,h);
        for(int p=0;p<w*h;p++){uint8_t rgb[]={pixels[4*p+2],pixels[4*p+1],pixels[4*p]};fwrite(rgb,3,1,f);}fclose(f);
    }}
    free(pixels);
    score_prepare();float l[513],r[513],out[1026];FILE *f=fopen("mix.f32","wb");
    for(int pos=0;pos<(int)(DURATION*48000);pos+=513){int n=MIN(513,(int)(DURATION*48000)-pos);
        score_render(l,r,n);for(int i=0;i<n;i++){out[i*2]=l[i];out[i*2+1]=r[i];}fwrite(out,8,n,f);}
    fclose(f);return 0;
}}
