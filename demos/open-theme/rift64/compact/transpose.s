| Transpose eight pixels at once. Turbo defers three fields and Warp defers five.
| The sound lookup and Copper areas are scratch until playback starts.
init:
 bsr generate
 | Expand each possible pixel into eight lanes for the bitplane conversion.
 lea transpose,a0
 moveq #0,d0
1:
 move.w d0,d1
 moveq #7,d2
2:
 move.b d1,d3
 and.b #1,d3
 move.b d3,(a0)+
 lsr.w #1,d1
 dbra d2,2b
 addq.b #1,d0
 bne 1b
 lea fields,a5
 lea scratch,a0
 moveq #5,d7
nextfield:
 lea (a0),a1
 lea IMG(a0),a4
 cmp.w #2,d7
 bne.s 1f
 lea 69*384(a0),a1
 bra braidcopy
1:
 cmp.w #3,d7
 beq.s 2f
 tst.w d7
 bne 7f
2:
 lea 104*384+193(a0),a1
 lea -1(a1),a3
6:
 move.b -(a3),(a1)+
.ifdef TURBO
 move.l a1,d0
 and.w #63,d0
 bne.s 4f
 bsr pollgfx
4:
.endif
 cmpa.l a4,a1
 blo 6b
 bra 7f
braidcopy:
 | A third turn shifts cylinder 0 to cylinder 2. Carry neutral inks
 | through unmodified. Row 207 is padding outside the strip sampler.
 move.l a0,a3
8:
 move.b (a3)+,d0
 cmp.b #64,d0
 blo 9f
 sub.b #64,d0
 cmp.b #64,d0
 bhs 9f
 add.b #192,d0
9:
 move.b d0,(a1)+
.ifdef TURBO
 move.l a1,d0
 and.w #31,d0
 bne.s 4f
 bsr pollgfx
4:
.endif
 cmpa.l a4,a1
 blo 8b
7:
 move.l a0,a1
 lea transpose,a2
 moveq #0,d0
 move.w #PLANE-1,d6
8:
 move.b (a1)+,d0
 move.l (a2,d0.w*8),d2
 move.l 4(a2,d0.w*8),d3
 .rept 7
 add.l d2,d2
 add.l d3,d3
 move.b (a1)+,d0
 or.l (a2,d0.w*8),d2
 or.l 4(a2,d0.w*8),d3
 .endr
 lea 3*PLANE(a5),a3
 move.b d2,(a3)
 lsr.w #8,d2
 move.b d2,2*PLANE(a5)
 swap d2
 move.b d2,PLANE(a5)
 lsr.w #8,d2
 move.b d2,(a5)+
 lea 4*PLANE(a3),a4
.ifdef TURBO
 cmp.w #1,d7
 beq.s 5f
.endif
 move.b d3,(a4)
 lsr.w #8,d3
 move.b d3,-PLANE(a4)
 swap d3
 move.b d3,-2*PLANE(a4)
 lsr.w #8,d3
 move.b d3,-3*PLANE(a4)
.ifdef TURBO
5:
 move.w d6,d1
 and.w #15,d1
 bne.s 6f
 bsr pollgfx
6:
.endif
 dbra d6,8b
 adda.l #7*PLANE,a5
 adda.l #IMG,a0
.ifdef TURBO
.ifndef WARP
 | Initial call handles fields 0..2. Later calls handle one field each.
 cmp.w #2,d7
 bls.s 1f
 subq.w #1,d7
 cmp.w #2,d7
 bne nextfield
1:
.endif
.else
 dbra d7,nextfield
.endif
 rts
