| Prefill 58 blocks in Warp and 24 otherwise. Resume on a private stack each frame,
| yielding before vertical blank. The first block only seeds overlap.
| Each packed table entry is a signed low sample plus a shifted high
| sample. Subtract the sign-extended low word before reading the high.
| 256 coefficients per 32 ms block. Fold the two mirrored quarters to
| halve the work during the inverse modified discrete cosine transform.
.equ pcm,scratch+204800
.equ waveset,scratch+12288
.equ model,scratch+8192
.equ history,model+512
.equ sums,model+1024
.equ overlap,model+2048
.equ window,model+3584
levels: .incbin "compact/vol.bin"
.balign 2
.ifdef TURBO
.equ lookup,pcm+398336+TABLEPAD
| D2 selects the low or high context nibble. Index the chosen table
| with the low state byte. Return symbol in D1 and update state D6.
unans:
 moveq #0,d1
 move.b d4,d1
 move.b 0(a4,d1.w),d1
 lsr.w d2,d1
 and.w #15,d1
 lsl.w #8,d1
 move.b d6,d1
 move.l (a1,d1.w*4),d1
 lsr.l #8,d6
 moveq #0,d0
 move.w d1,d0
.ifdef WARP
 mulu.w d0,d6
.else
 mulu.l d0,d6
.endif
 swap d1
 moveq #0,d0
 move.b d1,d0
 add.l d0,d6
 lsr.w #8,d1
 bra.s norm
take:
 moveq #1,d0
 lsl.l d2,d0
 subq.l #1,d0
 and.l d6,d0
 lsr.l d2,d6
norm:
 cmp.l #65536,d6
 bhs.s 2f
 lsl.l #8,d6
 move.b (a0)+,d6
 bra.s norm
2:
 rts
.endif
decode_music:
 move.l sp,host
 lea pcm-320,sp

 lea window,a3
 lea waveset,a2
 moveq #0,d4
trig:
 | cos((2*i+1)*pi/1024), sampled halfway between grid points.
 move.l d4,d0
 add.l d0,d0
 addq.l #1,d0
 muls.l #3294199,d1:d0
 moveq #10,d2
 lsr.l d2,d0
 moveq #22,d2
 lsl.l d2,d1
 or.l d1,d0
 bsr musiccos
 cmp.w #256,d4
 bhs.s 1f
 move.l d0,d2
 asr.l #5,d2
 move.w d2,-(a3)
1:
 lea levels+18(pc),a0
 move.l a2,a1
 moveq #22,d3
 moveq #0,d2
2:
 move.w (a0)+,d2
 move.l d0,d5
 muls.l d2,d1:d5
 move.w d1,d5
 swap d5
 addq.l #8,d5
 asr.l #4,d5
 move.w d5,2(a1)
 lea 8192(a1),a1
 dbra d3,2b
 addq.l #4,a2
 addq.w #1,d4
 cmp.w #1024,d4
 blo trig
 | Pair n with 255-n. The two phase indices sum to 767 for
 | even bins, or 255 for odd bins, modulo 1024.
 lea waveset,a2
 moveq #22,d4
4:
 moveq #0,d3
3:
 move.l d3,d0
 sub.w #3070,d0
 neg.w d0
 and.w #4092,d0
 move.w 2(a2,d3.w),d1
 ext.l d1
 moveq #0,d2
 move.w 2(a2,d0.w),d2
 swap d2
 add.l d1,d2
 move.l d2,(a2,d3.w)
 eor.w #2048,d0
 moveq #0,d2
 move.w 2(a2,d0.w),d2
 swap d2
 add.l d1,d2
 move.l d2,4096(a2,d3.w)
 addq.w #4,d3
 cmp.w #4096,d3
 blo 3b
 lea 8192(a2),a2
 dbra d4,4b
 lea model,a1
 moveq #63,d0
1:
 move.l #0x08000800,(a1)+
 dbra d0,1b
 move.w #575,d0
1:
 clr.l (a1)+
 dbra d0,1b
.ifdef TURBO
.include "turbo/stream.s"
.else
 lea tape,a0
 move.l (a0)+,d6
 moveq #-1,d7
 lea pcm-256,a5

block:
 lea sums,a2
 moveq #127,d0
1:
 clr.l (a2)+
 dbra d0,1b
 lea history,a4
 lea model,a1
 moveq #0,d4
 moveq #0,d5
freq:
 move.w d4,d0
 and.w #15,d0
 bne.s 1f
 bsr checkpoint
1:
 move.w d4,d0
 lsr.w #4,d0
 lsl.w #2,d0
 add.w d5,d0
 add.b (a4),d0
 add.w d0,d0
 moveq #0,d5
 bsr bit
 bcc skipbin
 move.w #128,d0
 moveq #0,d3
 bsr bit
 bcc.s 1f
 move.w #1024,d3
1:
 moveq #2,d0
 moveq #4,d5
2:
 add.w #128,d0
 bsr bit
 scs d1
 sub.w #128,d0
 add.w d0,d0
 and.w #2,d1
 add.w d1,d0
 dbra d5,2b
 and.l #62,d0
 sub.w #18,d0
 move.w d4,d1
 and.w #1,d1
 or.w d1,d0
 lsl.l #8,d0
 lsl.l #4,d0
 lea waveset,a3
 adda.l d0,a3
 move.w d4,d0
 mulu.w #1026,d0
 add.w #512,d0
 add.w d3,d0
 move.w d4,d1
 lsl.w #2,d1
 addq.w #2,d1
 lea sums,a2
 move.w #2046,d5
 moveq #7,d3
3:
 .rept 16
 and.w d5,d0
 move.l (a3,d0.w*2),d2
 add.l d2,(a2)+
 add.w d1,d0
 .endr
 bsr checkpoint
 dbra d3,3b
 moveq #2,d5
skipbin:
 move.w d5,d0
 lsr.w #1,d0
 move.b d0,(a4)+
 addq.w #1,d4
 cmp.w #256,d4
 blo freq
 | First half = -reverse(A), A. Second half = B, reverse(B).
 lea sums+512,a1
 lea overlap,a3
 lea window-512,a4
 lea window,a6
 moveq #127,d5
1:
 move.l -(a1),d1
 bsr split
 neg.w d0
 bsr mix
 move.w d5,d0
 and.w #31,d0
 bne.s 3f
 bsr checkpoint
3:
 dbra d5,1b
 moveq #127,d5
2:
 move.l (a1)+,d1
 bsr split
 bsr mix
 move.w d5,d0
 and.w #31,d0
 bne.s 3f
 bsr checkpoint
3:
 dbra d5,2b
.endif
 cmpa.l #pcm+100352,a5
 bls.s 2f
 cmpa.l #pcm+313344,a5
 bhi.s 2f
 bsr detail
2:
 addq.w #1,blocks
.ifdef WARP
 cmp.w #58,blocks
.else
 cmp.w #24,blocks
.endif
 bne.s 1f
 bsr pause
1:
 cmp.w #1314,blocks
 blo block
 clr.l resume
 bra.s yield
.ifdef WARP
checkpoint:
 btst #0,0xdff005
 beq.s 1f
 cmp.b #49,0xdff006
 blo.s 1f
 cmp.w #58,blocks
 bhs.s pause
1:
 rts
.else
checkpoint:
 | Yield at scanline 297 or later, leaving time to restore the host.
 cmp.w #24,blocks
 blo.s 1f
 move.l d0,-(sp)
 move.l 0xdff004,d0
 and.l #0x1ff00,d0
 cmp.l #0x12900,d0
 bhs.s 2f
 move.l (sp)+,d0
 bra.s 1f
2:
 move.l (sp)+,d0
 bra.s pause
1:
 rts
.endif
pause:
 movem.l d0-d7/a0-a6,-(sp)
 move.l sp,resume
yield:
 move.l host(pc),sp
 rts
.ifdef TURBO
.include "turbo/jobs.s"
.else
refill:
 tst.l resume
 beq.s 1b
 move.l sp,host
 move.l resume(pc),sp
 movem.l (sp)+,d0-d7/a0-a6
 rts
.endif
host: .long 0
resume: .long 0
blocks: .word 0
.ifndef TURBO
split:
 move.w d1,d0
 ext.l d0
 sub.l d0,d1
 swap d1
 rts
mix:
 muls.w (a4)+,d0
 add.l (a3),d0
 muls.w -(a6),d1
 move.l d1,(a3)+
 add.l #2097152,d0
 swap d0
 asr.w #6,d0
 move.b d0,(a5)+
 rts

.endif
| Paula reloads a 96 KiB page on its own. Set the following address
| well before each page boundary, in the same VBlank as the video update.
prefill:
 lea pcm,a0
 .irp chan,0xa0,0xb0
 move.l a0,\chan(a6)
 move.w #49152,\chan+4(a6)
 move.w #444,\chan+6(a6)
 move.w #64,\chan+8(a6)
 .endr
 rts
audio:
 move.w ticks(pc),d0
 lea pcm+98304,a0
 cmp.w #1,d0
 beq.s 1f
 adda.l #98304,a0
 cmp.w #800,d0
 beq.s 1f
 adda.l #98304,a0
 cmp.w #1400,d0
 bne.s 2f
1:
 move.l a0,0xa0(a6)
 move.l a0,0xb0(a6)
2:
 rts
