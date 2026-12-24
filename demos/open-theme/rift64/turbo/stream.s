| Expand the 16 rANS distributions into 256-slot tables. Each entry
| holds an 8-bit symbol, its rank and the 16-bit frequency.
 lea tape+512,a0
 lea lookup,a1
 moveq #15,d4
4:
 moveq #40,d3
 cmp.w #8,d4
 bhs.s 3f
 moveq #22,d3
3:
 moveq #0,d0
2:
 moveq #0,d1
 move.b (a0)+,d1
 beq.s 5f
 moveq #0,d2
1:
 move.b d0,(a1)+
 move.b d2,(a1)+
 move.w d1,(a1)+
 addq.w #1,d2
 cmp.w d1,d2
 blo.s 1b
5:
 addq.w #1,d0
 dbra d3,2b
 dbra d4,4b
.ifdef WARP
 lea audio_data,a0
.endif
 move.l (a0)+,d6
 move.w #23300,d7
 lea pcm-256,a5
 moveq #0,d4
block:
 lea sums,a2
 moveq #127,d0
1:
 clr.l (a2)+
 dbra d0,1b
 lea lookup,a1
 lea tape,a4
 cmp.w #390,blocks
 blo.s 1f
 lea 256(a4),a4
1:
 tst.w blocks
 beq.s gap
 sub.w #256,d4
 bra.s pending
| D4 carries a frequency gap across 256-bin block boundaries. Gaps
| of eight or more use a four-way bucket and a raw low-bit suffix.
gap:
 tst.w d7
 bne.s 1f
 move.w #4096,d4
 bra full
1:
 moveq #0,d2
 bsr unans
 cmp.w #8,d1
 blo.s 2f
 move.w d1,d2
 lsr.w #2,d2
 subq.w #1,d2
 and.w #3,d1
 addq.w #4,d1
 lsl.w d2,d1
 bsr take
 add.w d0,d1
2:
 add.w d1,d4
pending:
 cmp.w #256,d4
 bhs full
 moveq #4,d2
 bsr unans
 moveq #1,d2
 bsr take
 move.w d0,d3
 lsl.w #8,d3
 lsl.w #2,d3
 moveq #0,d0
 move.w d1,d0
 add.w d0,d0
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
.ifdef WARP
 moveq #1,d3
.else
 moveq #3,d3
.endif
3:
.ifdef WARP
 move.l d4,a6
 moveq #3,d4
.else
 moveq #1,d2
 move.w d2,-(sp)
.endif
4:
 .rept 16
 and.w d5,d0
 move.l (a3,d0.w*2),d2
 add.l d2,(a2)+
 add.w d1,d0
 .endr
.ifdef WARP
 dbra d4,4b
 move.l a6,d4
.else
 subq.w #1,(sp)
 bpl 4b
 addq.l #2,sp
.endif
 bsr checkpoint
 dbra d3,3b
 subq.w #1,d7
 addq.w #1,d4
 bra gap
full:
 | First half = -reverse(A), A. Second half = B, reverse(B).
 lea sums+512,a1
 lea overlap,a3
 lea window-512,a4
 lea window,a6
 moveq #127,d5
1:
 move.l -(a1),d1
 move.w d1,d0
 ext.l d0
 sub.l d0,d1
 swap d1
 neg.w d0
 muls.w (a4)+,d0
 add.l (a3),d0
 muls.w -(a6),d1
 move.l d1,(a3)+
 add.l #2097152,d0
 swap d0
 asr.w #6,d0
 move.b d0,(a5)+
 move.w d5,d0
 and.w #31,d0
 bne.s 3f
 bsr checkpoint
3:
 dbra d5,1b
 moveq #127,d5
2:
 move.l (a1)+,d1
 move.w d1,d0
 ext.l d0
 sub.l d0,d1
 swap d1
 muls.w (a4)+,d0
 add.l (a3),d0
 muls.w -(a6),d1
 move.l d1,(a3)+
 add.l #2097152,d0
 swap d0
 asr.w #6,d0
 move.b d0,(a5)+
 move.w d5,d0
 and.w #31,d0
 bne.s 3f
 bsr checkpoint
3:
 dbra d5,2b
