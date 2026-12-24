| Retain radius, two logarithms and angle for the opposite half-row.
| The flower pan is bounded to eight pixels, so its outer columns
| never enter the 288-pixel window, even on the mirrored half.
polar:
 lea -56(sp),sp
 move.l sp,a6
 moveq #96,d7
row:
 lea fields+30000,a4
 move.l #-184,d6
pixel:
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
 bsr ln
 move.l d0,Y(a6)
 move.l R(a6),d0
 add.l #6*Q,d0
 bsr ln
 product #482345
 move.l d0,J(a6)
 tst.w d6
 beq.s centre
 move.l R(a6),(a4)+
 move.l Y(a6),(a4)+
 move.l d0,(a4)+
 move.l A(a6),(a4)+
 move.l A(a6),d0
 sub.l #PI,d0
 bra.s both
mirrored:
 move.l -(a4),d0
 move.l -(a4),J(a6)
 move.l -(a4),Y(a6)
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
 cmp.w #-152,d6
 blt.s outside
 cmp.w #152,d6
 bgt.s outside
 bsr petal
 move.b d0,79872(a5)
outside:
 addq.l #1,a5
 addq.l #1,d6
 cmp.l #185,d6
 blt pixel
 lea 15(a5),a5
 dbra d7,row
 lea 56(sp),sp
 rts
shaft:
 move.l J(a6),d0
