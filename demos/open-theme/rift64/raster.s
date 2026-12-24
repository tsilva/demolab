| Derive the first plane address and a pair of DMA modulos from consecutive
| texture coordinates. Fine scroll handles the sub-word part of every move.
raster:
 moveq #0,d0
 move.w kind(pc),d0
 move.l #IMG,d1
 mulu.l d0,d1
 lea fields,a4
 adda.l d1,a4
 move.l back(pc),a0
 lea sine(pc),a1
.ifdef COMPACT
 lea shift,a2
 lea sections,a3
.else
 lea shift(pc),a2
 lea sections(pc),a3
.endif
 moveq #48,d3
 move.w local(pc),d5
 moveq #16,d4
 moveq #0,d6
 move.w #0x4e07,d7
 | Global pan on the eclipse and tunnel.
 tst.w d0
 beq calm
 cmp.w #1,d0
 beq logo
 cmp.w #2,d0
 beq fly
 cmp.w #3,d0
 beq twister
 cmp.w #4,d0
 beq still
 move.w d5,d6
 add.w d6,d6
 bra flower
calm:
 move.w d5,d1
 lsr.w #1,d1
 and.w #255,d1
 move.w (a1,d1.w*2),d2
 asr.w #3,d2
 add.w d2,d3
 lsr.w #1,d1
 move.w (a1,d1.w*2),d2
 asr.w #4,d2
 sub.w d2,d4
 bra shore
fly:
 move.w d5,d1
 and.w #255,d1
 move.w (a1,d1.w*2),d2
 asr.w #2,d2
 add.w d2,d3
 add.b d1,d1
 move.w (a1,d1.w*2),d2
 asr.w #4,d2
 add.w d2,d4
 move.w d5,d6
 add.w d6,d6
 bra tunnel
| d0 = X offset, d1 = source scanline, d2 = previous byte offset.
emit:
 mulu.w #48,d1
 add.w (a2,d0.w*4),d1
 cmp.w #0x4e07,d7
 bne 1f
 lea (a4,d1.w),a5
 move.l a5,imageptr
 bra 2f
1:
 sub.w d1,d2
 neg.w d2
 sub.w #40,d2
 move.w d2,-6(a0)
 move.w d2,-2(a0)
2:
 move.w d1,d2
.ifdef FAST
 move.w 2(a2,d0.w*4),6(a0)
 lea 16(a0),a0
.else
 move.w d7,(a0)+
 move.w #0xfffe,(a0)+
 move.w #0x102,(a0)+
 move.w 2(a2,d0.w*4),(a0)+
 move.l #0x01080008,(a0)+
 move.l #0x010a0008,(a0)+
.endif
 addq.w #1,d4
 add.w #0x100,d7
 cmp.w #0xfe07,d7
 rts
endlist:
 move.l #0xfffffffe,(a0)
 rts
still:
 lea 16*48+4(a4),a4
 move.l a4,imageptr
.ifdef FAST
 move.l #0x010244ff,(a0)+
.else
 move.l #0x010200ff,(a0)+
.endif
 move.l #0x01080008,(a0)+
 move.l #0x010a0008,(a0)+
 bra endlist
shore:
 move.w d3,d0
 move.w d4,d1
 cmp.w #146,d4
 blo 1f
 move.w d4,d6
 mulu.w #29,d6
 sub.w d5,d6
 sub.w d5,d6
 sub.w d5,d6
 and.w #255,d6
 move.w (a1,d6.w*2),d0
 asr.w #5,d0
 add.w d3,d0
1:
 bsr emit
 bne shore
 bra endlist
logo:
 move.w d5,d6
 add.w d6,d6
1:
 move.w d6,d0
 and.w #255,d0
 move.w (a1,d0.w*2),d0
 cmp.w #36,d5
 bhs 2f
 asr.w #2,d0
 bra 3f
2:
 asr.w #5,d0
3:
 add.w d3,d0
 move.w d4,d1
 addq.w #3,d6
 bsr emit
 bne 1b
 bra endlist
tunnel:
 move.w d6,d0
 and.w #255,d0
 move.w (a1,d0.w*2),d0
 asr.w #4,d0
 add.w d3,d0
 move.w d4,d1
 addq.w #1,d6
 bsr emit
 bne tunnel
 bra endlist
twister:
 move.w d5,d6
 add.w d5,d6
 add.w d6,d5
1:
 move.w d6,d0
 and.w #255,d0
 move.w (a1,d0.w*2),d1
 asr.w #2,d1
 add.w d5,d1
 and.w #255,d1
 move.w (a3,d1.w*2),d1
 move.w d6,d0
 lsr.w #1,d0
 and.w #255,d0
 move.w (a1,d0.w*2),d0
 asr.w #2,d0
 add.w d3,d0
 addq.w #1,d5
 addq.w #2,d6
 bsr emit
 bne 1b
 bra endlist
flower:
 move.w d6,d0
 and.w #255,d0
 move.w (a1,d0.w*2),d0
 asr.w #4,d0
 add.w d3,d0
 move.w d6,d1
 add.w #64,d1
 and.w #255,d1
 move.w (a1,d1.w*2),d1
 asr.w #4,d1
 add.w d4,d1
 addq.w #2,d6
 bsr emit
 bne flower
 bra endlist
