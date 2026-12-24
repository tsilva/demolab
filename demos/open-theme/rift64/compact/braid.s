| The other two thirds come from a permutation of this material order.
cylinders:
 .word 29,68
 .long 0
 .word 4,102
 .long 52429
 .word 2,102
 .long 146801
 .word 9,53
 .long 849347
base:
 .incbin "compact/base.bin"
.balign 2
makebraid:
 lea -56(sp),sp
 move.l sp,a6
 moveq #0,d7
brow:
 lea base(pc),a0
 move.l a5,a1
.ifdef TURBO
 lea paintmem,a2
 moveq #95,d0
1:
 move.l (a0)+,(a1)+
 .rept 4
 move.l #-128*Q,(a2)+
 .endr
 bsr pollgfx
.else
 lea scratch+IMG*4,a2
 move.w #383,d0
1:
 move.b (a0)+,(a1)+
 move.l #-128*Q,(a2)+
.endif
 dbra d0,1b
 move.l d7,d0
 muls.l #6588397,d0
 divu.l #207,d0
 move.l d0,T(a6)
 moveq #0,d6
cylinder:
 move.w d6,d0
 and.w #3,d0
 lea cylinders(pc,d0.w*8),a3
 moveq #0,d0
 move.w d6,d0
 lsr.w #2,d0
 muls.l #2196132,d0
 add.l T(a6),d0
 add.l 4(a3),d0
 move.l d0,A(a6)
 bsr cosine
 moveq #0,d1
 move.w 2(a3),d1
 muls.l d1,d0
 move.l d0,X(a6)
 move.l A(a6),d0
 bsr sinus
 moveq #0,d1
 move.w 2(a3),d1
 muls.l d0,d1
 move.l d1,Z(a6)
 product #429916
 move.l d0,F(a6)
 move.l T(a6),d0
 muls.l #3,d0
 bsr sinus
 add.l d0,d0
 add.l #32*Q,d0
 move.l d0,PANEL(a6)
 moveq #0,d4
 move.w (a3),d4
 move.l X(a6),d0
 round0
 sub.w d4,d0
 add.w #192,d0
 move.w d0,d5
 add.w d4,d0
 add.w d4,d0
 move.w d0,J(a6)
.ifdef TURBO
 lea paintmem,a2
bcol:
 bsr pollgfx
.else
 lea scratch+IMG*4,a2
bcol:
.endif
 move.w d5,d0
 sub.w #192,d0
 swap d0
 clr.w d0
 lsl.l #4,d0
 sub.l X(a6),d0
 divs.l d4,d0
 move.l d0,U(a6)
 abs0
 cmp.l #Q,d0
 bhi bskip
 product d0
 neg.l d0
 add.l #Q,d0
 beq.s 1f
 bsr root
1:
 move.l d0,V(a6)
 muls.l d4,d0
 add.l Z(a6),d0
 cmp.l (a2,d5.w*4),d0
 ble bskip
 move.l d0,(a2,d5.w*4)
 moveq #63,d3
 cmp.l #Q/4,V(a6)
 blo bwrite
 move.l U(a6),d0
 abs0
 move.l V(a6),d2
 cmp.l d2,d0
 bls.s 2f
 exg d0,d2
2:
 move.l d0,d1
 lsr.l #8,d1
 lsr.l #4,d1
 swap d0
 clr.w d0
 lsl.l #4,d0
 divu.l d2,d1:d0
.ifdef FAST
 bsr atan
.else
 lea atanpoly(pc),a0
 moveq #6,d3
 bsr poly
.endif
 move.l d0,d2
 move.l U(a6),d0
 abs0
 cmp.l V(a6),d0
 bls.s 3f
 neg.l d2
 add.l #1647099,d2
3:
 tst.l U(a6)
 bpl.s 4f
 neg.l d2
4:
 add.l F(a6),d2
 cmp.w #10,d4
 blo.s 5f
 moveq #61,d3
 cmp.l #39846,d0
 blo.s bwrite
 moveq #7,d3
 cmp.l #89129,d0
 blo.s bwrite
5:
 move.l d2,d0
 add.l #838861,d0
 abs0
 moveq #63,d3
 cmp.l #56623,d0
 blo.s bwrite
 move.l d2,d0
 muls.l #26,d2
 add.l PANEL(a6),d2
 move.l d2,H(a6)
 muls.l #5,d0
 bsr sinus
 muls.l #3,d0
 add.l H(a6),d0
 byte0
 move.w d6,d3
 lsr.w #2,d3
 cmp.w #29,d4
 beq.s 6f
 addq.w #1,d3
 cmp.w #3,d3
 blo.s 6f
 moveq #0,d3
6:
 addq.w #1,d3
 lsl.w #6,d3
 or.b d0,d3
bwrite:
 move.b d3,(a5,d5.w)
bskip:
 addq.w #1,d5
 cmp.w J(a6),d5
 ble bcol
 addq.w #1,d6
 cmp.w #12,d6
 blo cylinder
 lea 384(a5),a5
 addq.w #1,d7
 cmp.w #69,d7
 blo brow
 lea 56(sp),sp
 rts
