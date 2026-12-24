| Fixed-point reconstruction. All coordinates except the pixel counters are
| signed 12.20. d0-d3 are scratch for the elementary functions.
.equ Q,1048576
.equ PI,3294199
.macro product operand
 muls.l \operand,d1:d0
 move.w d1,d0
 swap d0
 asr.l #4,d0
.endm
.macro abs0
 tst.l d0
 bpl.s 8f
 neg.l d0
8:
.endm
.macro round0
 add.l #524288,d0
 swap d0
 asr.w #4,d0
.endm
.macro byte0
 swap d0
 asr.w #4,d0
 and.w #63,d0
.endm
| Evaluate a polynomial with Horner's rule.
poly:
 move.l d0,d2
 move.l (a0)+,d0
1:
 product d2
 add.l (a0)+,d0
 dbra d3,1b
 rts
atanpoly: .long 55508,-234643,333173,-33735,-345165,-154,1048567,0
logpoly: .long 10611,-55182,137119,-233663,342857,-523456,1048531,1
sinpoly: .long 44,-3323,139805,-2796201,16777216
exppoly: .long 4886040,-24414881,57352141,-85116419,86661648,-57338810,18873689
.ifdef FAST
.include "fast/math.s"
.else
ln:
 bfffo d0{#0:#32},d3
 sub.w #11,d3
 bpl.s 1f
 neg.w d3
 lsr.l d3,d0
 neg.w d3
 bra.s 2f
1:
 lsl.l d3,d0
2:
 muls.w #1,d3
 muls.l #-726817,d3
 move.l d3,-(sp)
 sub.l #Q,d0
 lea logpoly(pc),a0
 moveq #6,d3
 bsr poly
 add.l (sp)+,d0
 rts
cosine:
 add.l #1647099,d0
sinus:
 divsl.l #6588397,d1:d0
 move.l d1,d0
 cmp.l #PI,d0
 ble.s 1f
 sub.l #6588397,d0
1:
 cmp.l #-PI,d0
 bge.s 2f
 add.l #6588397,d0
2:
 cmp.l #1647099,d0
 ble.s 3f
 neg.l d0
 add.l #PI,d0
3:
 cmp.l #-1647099,d0
 bge.s 4f
 neg.l d0
 sub.l #PI,d0
4:
 move.l d0,-(sp)
 product d0
 lea sinpoly(pc),a0
 moveq #3,d3
 bsr poly
 product (sp)+
 asr.l #4,d0
 rts
root:
 | Newton steps for sqrt(d0/Q)*Q. The input is strictly positive.
 bfffo d0{#0:#32},d1
 moveq #53,d2
 sub.w d1,d2
 lsr.w #1,d2
 moveq #1,d3
 lsl.l d2,d3
 move.l d0,d2
 .rept 5
 move.l d2,d0
 moveq #12,d1
 lsr.l d1,d0
 move.l d0,d1
 move.l d2,d0
 swap d0
 clr.w d0
 lsl.l #4,d0
 divu.l d3,d1:d0
 add.l d0,d3
 lsr.l #1,d3
 .endr
 move.l d3,d0
 rts
.endif
| a6 holds per-ray temporaries. Two point-symmetric fields share polar math.
.equ R,0
.equ A,4
.equ T,8
.equ Z,12
.equ AX,16
.equ PANEL,20
.equ F,24
.equ V,28
.equ U,32
.equ H,36
.equ J,40
.equ X,44
.equ Y,48
| Output both fields offset by one IMG. Only rows 8 through 104 and
| columns 8 through 376 can reach the viewport after point reflection.
.ifdef FAST
.include "fast/rays.s"
.else
polar:
 lea -56(sp),sp
 move.l sp,a6
 moveq #96,d7
row:
 move.l #-184,d6
pixel:
 move.l d6,d0
 muls.w d0,d0
 move.l d7,d1
 muls.w d1,d1
 add.l d1,d0
 bne.s 1f
 moveq #1,d0
1:
 lsl.l #8,d0
 lsl.l #6,d0
 bsr root
 lsl.l #3,d0
 move.l d0,R(a6)
 move.l d6,d0
 abs0
 move.l d7,d1
 cmp.l d1,d0
 bhs.s 2f
 exg d0,d1
2:
 tst.l d0
 bne.s 3f
 moveq #1,d0
3:
 swap d1
 lsl.l #4,d1
 divu.l d0,d1
 move.l d1,d0
 lea atanpoly(pc),a0
 moveq #6,d3
 bsr poly
 move.l d6,d1
 bpl.s 4f
 neg.l d1
4:
 cmp.l d7,d1
 bhs.s 5f
 neg.l d0
 add.l #1647099,d0
5:
 tst.l d6
 bpl.s 6f
 neg.l d0
 add.l #PI,d0
6:
 neg.l d0
 move.l d0,A(a6)
 bsr shaft
 move.b d0,(a5)
 bsr petal
 move.b d0,79872(a5)
 addq.l #1,a5
 addq.l #1,d6
 cmp.l #185,d6
 blt pixel
 lea 15(a5),a5
 dbra d7,row
 lea 56(sp),sp
 rts
shaft:
 move.l R(a6),d0
 add.l #6*Q,d0
 bsr ln
 product #482345
.endif
.ifdef WARP
.include "warp/shaft.s"
.else
 add.l A(a6),d0
 move.l d0,T(a6)
 lsl.l #2,d0
 bsr cosine
 move.l d0,F(a6)
 product #146801
 add.l #901775,d0
 product R(a6)
 and.l #0xfffffff,d0
 cmp.l #6*Q,d0
 bge.s 1f
 moveq #63,d0
 rts
1:
 lsr.l #3,d0
 add.l #Q,d0
 bsr ln
 product #2569011
 move.l d0,Z(a6)
 and.l #Q-1,d0
 move.l d0,d4
 cmp.l #Q/2,d0
 blo.s 2f
 neg.l d0
 add.l #Q,d0
2:
 move.l d0,PANEL(a6)
 move.l T(a6),d0
 product #5340354
 and.l #Q-1,d0
 move.l d0,d5
 cmp.l #Q/2,d0
 blo.s 3f
 neg.l d0
 add.l #Q,d0
3:
 move.l d0,AX(a6)
 cmp.l #Q/2-91226,d5
 bls.s 4f
 cmp.l #Q/2+91226,d5
 bhs.s 4f
 cmp.l #241172,d4
 bls.s 4f
 cmp.l #838861,d4
 bhs.s 4f
 move.l F(a6),d0
 muls.l #10,d0
 moveq #-64,d5
 bra.s phase
4:
 cmp.l #39846,PANEL(a6)
 blo.s 5f
 cmp.l #27263,d0
 bhs.s 6f
5:
 lsl.l #2,d0
 moveq #-128,d5
 bra.s phase
6:
 move.l T(a6),d0
 product #5340354
 and.l #2*Q-1,d0
 cmp.l #241229,d0
 blo.s 7f
 cmp.l #2*Q-241229,d0
 blo.s walls
7:
 move.l AX(a6),d0
 muls.l #22,d0
 moveq #64,d5
phase:
 move.l Z(a6),d1
 muls.l #28,d1
 add.l d1,d0
 byte0
 add.b d5,d0
 rts
walls:
 move.l T(a6),d0
 lsl.l #2,d0
 bsr sinus
 muls.l #7,d0
 move.l d0,d5
 move.l T(a6),d0
 lsl.l #3,d0
 bsr cosine
 lsl.l #3,d0
 add.l d0,d5
 move.l T(a6),d0
 lsl.l #5,d0
 bsr cosine
 muls.l #6,d0
 add.l d0,d5
 move.l Z(a6),d0
 muls.l #9,d0
 bsr sinus
 muls.l #6,d0
 add.l d0,d5
 add.l #5*Q,d5
 move.l AX(a6),d0
 cmp.l #83886,d0
 bhs.s 4f
 add.l #11*Q,d5
4:
 cmp.l #335544,d0
 bhs.s 6f
 moveq #0,d3
5:
 cmp.l #83886,d0
 blo.s 7f
 sub.l #83886,d0
 addq.w #1,d3
 bra 5b
7:
 move.w d3,-(sp)
 product #13107200
 lea exppoly(pc),a0
 moveq #5,d3
 bsr poly
 move.w (sp)+,d3
 bra.s 7f
5:
 product #50160
7:
 dbra d3,5b
 add.l d0,d5
6:
 cmp.l #83886,PANEL(a6)
 bhs.s 1f
 add.l #9*Q,d5
1:
 sub.l #419430,d4
 bpl.s 2f
 neg.l d4
2:
 cmp.l #20972,d4
 bhs.s 3f
 add.l #7*Q,d5
3:
 move.l d5,d0
 round0
 bpl.s 4f
 moveq #0,d0
4:
 rts
.endif
petal:
 move.l R(a6),d0
 cmp.l #10*Q,d0
 bhs.s 1f
 muls.l #-3,d0
 add.l #63*Q,d0
 round0
 rts
1:
.ifdef WARP
 | Both pixels on this ray share the radial leaf index and remainder.
 move.l Y(a6),d0
 move.l AX(a6),d4
 move.l d0,Z(a6)
.else
.ifdef FAST
 move.l Y(a6),d0
 sub.l #2514375,d0
.else
 bsr ln
 sub.l #2514375,d0
.endif
 move.l d0,Z(a6)
 sub.l #308000,d0
 bpl.s 2f
 moveq #0,d0
2:
 divu.l #322421,d0
 move.l d0,d4
 muls.l #322421,d0
 sub.l d0,Z(a6)
.endif
leaf:
 move.l Z(a6),d0
 sub.l #136315,d0
 product #2222981
 move.l d0,V(a6)
 product d0
 move.l #Q,d5
 sub.l d0,d5
.ifdef WARP
 ble noleaf
.else
 ble smaller
.endif
 move.l Z(a6),d0
 product #2831155
 move.l A(a6),d1
 muls.l #10,d1
 add.l d1,d0
 product #333772
 move.l d4,d1
 addq.l #1,d1
 lsl.l #8,d1
 lsl.l #8,d1
 lsl.l #4,d1
 add.l d1,d0
 and.l #2*Q-1,d0
 sub.l #Q,d0
 move.l d0,U(a6)
 product d0
 product #1625293
 sub.l d0,d5
 bgt.s leafhit
smaller:
 sub.l #322421,Z(a6)
 addq.l #1,d4
 cmp.l #10,d4
 blo leaf
noleaf:
 moveq #0,d0
 rts
leafhit:
 move.l d5,d0
 bsr root
 move.l d0,H(a6)
 cmp.l #513802,d0
 bls.s 1f
 cmp.l #587203,d0
 bhs.s 1f
 moveq #63,d0
 rts
1:
 move.l U(a6),d0
 abs0
 cmp.l #39846,d0
 bhs.s 2f
 cmp.l #157286,V(a6)
 ble.s 2f
 moveq #62,d0
 rts
2:
 move.l H(a6),d0
 cmp.l #534774,d0
 bhs.s chrome
 cmp.l #293601,d0
 bhs.s shade
 cmp.l #178258,d0
 bls.s shade
 move.l R(a6),d0
 lsr.l #1,d0
 move.l U(a6),d1
 muls.l #5,d1
 add.l d1,d0
 move.l d0,d5
 moveq #-128,d3
 bra finishleaf
shade:
 product d0
 product H(a6)
 muls.l #35,d0
 move.l d0,d5
 move.l U(a6),d0
 product #13610516
 add.l d5,d0
 add.l #5*Q,d0
 round0
 bpl.s 3f
 moveq #0,d0
3:
 rts
chrome:
 move.l R(a6),d0
 product #566231
 move.l d0,d5
 move.l U(a6),d0
 product #25983713
 add.l d0,d5
 move.l V(a6),d0
 muls.l #9,d0
 add.l d0,d5
 move.l H(a6),d0
 muls.l #3,d0
 add.l V(a6),d0
 bsr cosine
 muls.l #13,d0
 add.l d0,d5
 move.l A(a6),d0
 lsl.l #2,d0
 add.l V(a6),d0
 bsr sinus
 muls.l #10,d0
 add.l d0,d5
 move.l d4,d0
 divu.w #3,d0
 swap d0
 addq.w #1,d0
 lsl.w #6,d0
 move.b d0,d3
finishleaf:
 move.l d4,d0
 muls.l #7,d0
 swap d0
 lsl.l #4,d0
 add.l d5,d0
 byte0
 add.b d3,d0
 rts
