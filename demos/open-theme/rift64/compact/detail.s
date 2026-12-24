| 8 ms high-band residuals quantized against short waveform vectors
| taken from the same recording. Index, offset, sign and scale per block.
detail:
.ifdef FAST
 move.l a0,-(sp)
 lea -256(a5),a0
 lea vectors,a1
 lea 520(a1),a2
 move.w blocks(pc),d2
 sub.w #393,d2
 lea (a2,d2.w*4),a2
 move.w #3,-(sp)
.else
 lea pcm+100352,a0
 lea vectors,a1
 lea 520(a1),a2
 move.w #3327,d7
.endif
1:
 moveq #0,d0
 move.b (a2)+,d0
 move.w d0,d1
 and.w #3,d1
 lsl.w #7,d1
 lea (a1,d1.w),a3
 move.w d0,d1
 lsr.w #2,d1
 and.w #3,d1
 mulu.w #11,d1
 adda.w d1,a3
 move.w d0,d1
 lsr.w #5,d1
 move.b 512(a1,d1.w),d1
 btst #4,d0
 beq.s 2f
 neg.w d1
2:
 moveq #63,d2
3:
 move.b (a3)+,d3
 ext.w d3
 muls.w d1,d3
 addq.w #8,d3
 asr.w #4,d3
 add.b d3,(a0)+
 dbra d2,3b
.ifdef FAST
 bsr checkpoint
 subq.w #1,(sp)
 bpl 1b
 addq.l #2,sp
 move.l (sp)+,a0
.else
 dbra d7,1b
.endif
 rts
