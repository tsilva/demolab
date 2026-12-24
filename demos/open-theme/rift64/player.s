| Decode the 3-bit adaptive delta stream ahead of Paula. 256 samples per
| tick vs ~250 consumed leaves the producer safely ahead in the 64K ring.
.ifndef SILENT
prefill:
 lea pulse,a0
 move.l a0,source
 lea ring,a0
 move.l a0,output
 move.w #63,d7
1:
 bsr audio
 dbra d7,1b
 lea ring,a0
 .irp chan,0xa0,0xb0
 move.l a0,\chan(a6)
 move.w #32768,\chan+4(a6)
 move.w #284,\chan+6(a6)
 move.w #64,\chan+8(a6)
 .endr
 rts
audio:
 move.l source(pc),a0
 lea pulseEnd,a1
 cmpa.l a1,a0
 bhs 2f
 move.l output(pc),a1
 lea steps(pc),a2
 move.w sample(pc),d2
 move.w scale(pc),d3
 moveq #31,d6
1:
 .irp pos,0,3,6,9,12,15,18,21
 bfextu (a0){#\pos:#3},d0
 lea (a2,d3.w),a3
 add.w (a3,d0.w*4),d2
 move.b d2,(a1)+
 move.w 2(a3,d0.w*4),d3
 .endr
 addq.l #3,a0
 dbra d6,1b
 move.w d2,sample
 move.w d3,scale
 move.l a0,source
 lea ring+65536,a2
 cmpa.l a2,a1
 bne 1f
 lea ring,a1
1:
 move.l a1,output
2:
 rts
source: .long 0
output: .long 0
sample: .word 0
scale: .word 0
.endif
