| Decode the compressed recording before taking over the machine.
| 256 coefficients per 32 ms block. Fold the two mirrored quarters to
| halve the work during the inverse modified discrete cosine transform.
.equ pcm,scratch+IMG
.equ model,scratch
.equ history,scratch+512
.equ sums,scratch+1024
.equ overlap,scratch+2048
.equ window,scratch+3584
levels: .incbin "compact/vol.bin"
.balign 2
decode_music:
 lea window,a3
 lea scratch+4096,a2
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
 bsr cosine
 cmp.w #256,d4
 bhs.s 1f
 move.l d0,d2
 asr.l #5,d2
 move.w d2,-(a3)
1:
 lea levels(pc),a0
 move.l a2,a1
 moveq #31,d3
 moveq #0,d2
2:
 move.w (a0)+,d2
 move.l d0,d5
 muls.l d2,d1:d5
 move.w d1,d5
 swap d5
 addq.l #8,d5
 asr.l #4,d5
 move.w d5,(a1)
 lea 2048(a1),a1
 dbra d3,2b
 addq.l #2,a2
 addq.w #1,d4
 cmp.w #1024,d4
 blo trig
 lea model,a1
 moveq #63,d0
1:
 move.l #0x08000800,(a1)+
 dbra d0,1b
 move.w #575,d0
1:
 clr.l (a1)+
 dbra d0,1b
 lea tape,a0
 move.l (a0)+,d6
 moveq #-1,d7
 lea pcm-256,a5
 move.w #1313,-(sp)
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
 lsl.l #8,d0
 lsl.l #2,d0
 lea scratch+4096,a3
 adda.l d0,a3
 move.w d4,d0
 mulu.w #1026,d0
 add.w #512,d0
 add.w d3,d0
 move.w d4,d1
 lsl.w #2,d1
 addq.w #2,d1
 lea sums,a2
 moveq #31,d3
3:
 .rept 8
 and.w #2046,d0
 move.w (a3,d0.w),d2
 add.w d2,(a2)+
 add.w d1,d0
 .endr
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
 lea sums+256,a1
 lea sums+256,a2
 lea overlap,a3
 lea window-512,a4
 lea window,a6
 moveq #127,d5
1:
 move.w -(a1),d0
 neg.w d0
 move.w (a2)+,d1
 bsr mix
 dbra d5,1b
 moveq #127,d5
2:
 move.w (a1)+,d0
 move.w -(a2),d1
 bsr mix
 dbra d5,2b
 subq.w #1,(sp)
 bpl block
 addq.l #2,sp
 lea pcm+393216,a0
1:
 clr.l (a5)+
 cmpa.l a0,a5
 blo 1b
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
