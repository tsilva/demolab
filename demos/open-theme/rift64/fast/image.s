.ifndef TURBO
.equ paintmem,fields
.endif
| Decode the three cropped paintings. The predictor works on compact color
| indices. A per-field remap restores the actual AGA indices before transpose.
paintings:
 | Precompute the clipped gradients scaled by the model stride.
 lea paintmem+4096,a0
 move.w #-255,d0
1:
 move.w d0,d1
 cmp.w #-2,d1
 bge.s 2f
 moveq #-2,d1
2:
 cmp.w #2,d1
 ble.s 3f
 moveq #2,d1
3:
 muls.w #40,d1
 move.w d1,(a0,d0.w*2)
 muls.w #5,d1
 move.w d1,1024(a0,d0.w*2)
 muls.w #5,d1
 move.w d1,2048(a0,d0.w*2)
 addq.w #1,d0
 cmp.w #256,d0
 blt.s 1b
 lea rects,a0
 lea desc(pc),a1
 moveq #2,d0
1:
 move.l (a0)+,(a1)+
 move.w (a0)+,(a1)+
 moveq #0,d1
 move.w (a0)+,d1
 move.l a0,(a1)+
 adda.w d1,a0
 dbra d0,1b
 move.l (a0)+,d6
 moveq #-1,d7
 lea desc(pc),a4
 lea scratch,a5
 bsr paint
 lea scratch+IMG,a5
 bsr paint
.ifdef TURBO
 movem.l d6-d7/a0/a4,painting
 rts
painting: .space 16
.else
 lea scratch+IMG*4,a5
 bra paint
.endif
desc: .space 30
paint:
 lea paintmem,a1
 move.w #629,d0
1:
 move.l #0x08000800,(a1)+
.ifdef TURBO
 bsr pollgfx
.endif
 dbra d0,1b
 lea paintmem,a1
 clr.b 8191(a1)
 lea 8192(a1),a2
 moveq #0,d0
.ifdef TURBO
 move.w #287,d1
1:
 move.l d0,(a2)+
 bsr pollgfx
.else
 move.w #19999,d1
1:
 move.l d0,(a2)+
.endif
 dbra d1,1b
 lea 8192+384(a1),a2
 adda.w (a4),a5
 move.w 4(a4),d5
 move.l 6(a4),a3
yline:
 move.w 2(a4),d4
xline:
 | Flat neighborhoods can bypass the full predictor on zero residuals.
 move.b -1(a2),d1
 cmp.b -384(a2),d1
 bne.s regular
 cmp.b -385(a2),d1
 bne.s regular
 cmp.b -383(a2),d1
 bne.s regular
 moveq #0,d0
 bsr bit
 bcs.s different
 move.b -1(a2),d0
 move.b d0,(a2)+
 move.b (a3,d0.w),(a5)+
 bra nextpixel
different:
 | Reconstruct the sign and suffix in the zero context.
 clr.w -(sp)
 bsr nonzero
 bra.s signed
regular:
 | Context = 25 * q(left - diagonal) + 5 * q(up - diagonal)
 |           + q(upper right - up), where q clips to [-2, 2].
 moveq #0,d0
 move.b -1(a2),d0
 moveq #0,d1
 move.b -384(a2),d1
 moveq #0,d2
 move.b -385(a2),d2
 sub.w d2,d0
 sub.w d2,d1
 moveq #0,d3
 move.b -383(a2),d3
 sub.w d1,d3
 sub.w d2,d3
 move.w 6144(a1,d0.w*2),d0
 add.w 5120(a1,d1.w*2),d0
 add.w 4096(a1,d3.w*2),d0
 move.w d0,-(sp)
 bpl.s 1f
 neg.w d0
1:
 adda.w d0,a1
 bsr value
signed:
 move.w (sp)+,d1
 bpl.s 1f
 neg.w d0
1:
 moveq #0,d1
 move.b -1(a2),d1
 moveq #0,d2
 move.b -384(a2),d2
 cmp.w d1,d2
 bhs.s 2f
 exg d1,d2
2:
 moveq #0,d3
 move.b -385(a2),d3
 cmp.w d2,d3
 bhs.s 3f
 cmp.w d1,d3
 bls.s 4f
 add.w d2,d1
 sub.w d3,d1
 bra.s 3f
4:
 move.w d2,d1
3:
 add.b d0,d1
 move.b d1,(a2)+
 move.b (a3,d1.w),(a5)+
nextpixel:
.ifdef TURBO
 move.w d4,d0
 and.w #7,d0
 bne.s 1f
 bsr pollgfx
1:
.endif
 subq.w #1,d4
 bne xline
 move.w #384,d0
 sub.w 2(a4),d0
 adda.w d0,a5
 adda.w d0,a2
.ifdef TURBO
 | Recycle two rows after retaining their last predictor row.
 cmpa.l #paintmem+8192+3*384,a2
 blo.s 1f
 lea -384(a2),a2
 lea -768(a2),a6
 moveq #95,d0
2:
 move.l (a2)+,(a6)+
 dbra d0,2b
 move.l a6,a2
1:
.endif
 subq.w #1,d5
 bne yline
 lea 10(a4),a4
 rts
| Signed magnitude. Zero gets a single decision. Otherwise a unary length
| and a binary suffix follow the sign. Carry returns the decoded decision.
value:
 moveq #0,d0
 bsr bit
 bcc.s zero
nonzero:
 moveq #2,d0
 bsr bit
 scs -(sp)
 moveq #2,d0
1:
 addq.w #2,d0
 bsr bit
 bcs 1b
 moveq #1,d3
 add.w #16,d0
 bra.s 2f
1:
 bsr bit
 addx.w d3,d3
2:
 subq.w #2,d0
 cmp.w #20,d0
 bhs 1b
 move.w d3,d0
 tst.b (sp)+
 beq.s zero
 neg.w d0
zero:
 lea paintmem,a1
 rts
bit:
 moveq #12,d1
 move.l d7,d2
 lsr.l d1,d2
 moveq #0,d1
 move.w (a1,d0.w),d1
 mulu.l d1,d2
 cmp.l d2,d6
 bhs.s one
 move.l d2,d7
 neg.w d1
 add.w #4096,d1
 lsr.w #5,d1
 add.w d1,(a1,d0.w)
 cmp.l #0x1000000,d7
 bhs.s 1f
 lsl.l #8,d7
 lsl.l #8,d6
 move.b (a0)+,d6
1:
 moveq #0,d1
 lsr.b #1,d1
 rts
one:
 sub.l d2,d6
 sub.l d2,d7
 lsr.w #5,d1
 sub.w d1,(a1,d0.w)
 cmp.l #0x1000000,d7
 bhs.s 1f
 lsl.l #8,d7
 lsl.l #8,d6
 move.b (a0)+,d6
1:
 moveq #1,d1
 lsr.b #1,d1
 rts
