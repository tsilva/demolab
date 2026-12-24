| Reuse polar coordinates and logarithms on the opposite half-row.
| Turbo delays the flower logarithm until its background pass.
| The flower pan is bounded to eight pixels, so its outer columns
| never enter the 288-pixel window, even on the mirrored half.
polar:
 lea -56(sp),sp
 move.l sp,a6
.ifdef TURBO
 lea cache,a3
.endif
 moveq #96,d7
row:
.ifdef WARP
 lea fields+3*IMG+68000,a4
.else
 lea fields+30000,a4
.endif
 move.l #-184,d6
pixel:
.ifdef WARP
 bsr pollgfx
.endif
 tst.w d6
 bgt mirrored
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
.ifdef WARP
 bsr genroot
.else
 bsr root
.endif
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
 bsr atan
 move.l d6,d1
 bpl.s 4f
 neg.l d1
4:
 cmp.l d7,d1
 bhs.s 5f
 neg.l d0
 add.l #1647099,d0
5:
 move.l d0,A(a6)
 move.l R(a6),d0
.ifndef TURBO
 bsr ln
 move.l d0,Y(a6)
 move.l R(a6),d0
.endif
 add.l #6*Q,d0
 bsr ln
 product #482345
 move.l d0,J(a6)
.ifdef TURBO
 | Store radius and angle once for the later flower pass.
 cmp.w #-152,d6
 blt.s 7f
 move.l R(a6),(a3)+
 move.l A(a6),(a3)+
7:
 tst.w d6
 beq.s centre
 tst.w d7
 beq.s 8f
 cmp.w #-96,d6
 bge.s 9f
8:
 move.l R(a6),(a4)+
 move.l d0,(a4)+
 move.l A(a6),(a4)+
9:
.else
 tst.w d6
 beq.s centre
 move.l R(a6),(a4)+
 move.l Y(a6),(a4)+
 move.l d0,(a4)+
 move.l A(a6),(a4)+
.endif
 move.l A(a6),d0
 sub.l #PI,d0
 bra.s both
mirrored:
 move.l -(a4),d0
 move.l -(a4),J(a6)
.ifndef TURBO
 move.l -(a4),Y(a6)
.endif
 move.l -(a4),R(a6)
 bra.s right
centre:
 move.l A(a6),d0
right:
 neg.l d0
both:
 move.l d0,A(a6)
 bsr shaft
 move.b d0,(a5)
.ifdef TURBO
 addq.l #1,a5
 addq.l #1,d6
 | The inner 96 pixels come from a quarter turn of the opposite quadrant.
 cmp.w #1,d6
 bne.s 1f
 tst.w d7
 beq.s 1f
 lea 96(a5),a5
 moveq #97,d6
1:
.else
 cmp.w #-152,d6
 blt.s outside
 cmp.w #152,d6
 bgt.s outside
 bsr petal
 move.b d0,79872(a5)
outside:
 addq.l #1,a5
 addq.l #1,d6
.endif
 cmp.l #185,d6
 blt pixel
 lea 15(a5),a5
 dbra d7,row
 lea 56(sp),sp
 rts
shaft:
 move.l J(a6),d0
.ifdef WARP
 bra shaft2
.endif
