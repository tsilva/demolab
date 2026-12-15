project:
| Reflect an 80 by 44 octant into a 160 by 88 log-polar field.
 lea quadrant,a0
 lea map+44*320+160,a1
 lea map+44*320+158,a2
 lea map+43*320+160,a3
 lea map+43*320+158,a4
 moveq #43,d7
1:
 moveq #0,d0
 moveq #0,d1
 moveq #79,d6
2:
 add.b (a0)+,d0
 add.b (a0)+,d1
 move.w d0,d2
 lsl.w #8,d2
 move.b d1,d2
 move.w d2,(a1)+
 neg.b d2
 move.w d2,(a3)+
 add.b #128,d2
 move.w d2,(a2)
 subq.w #2,a2
 neg.b d2
 move.w d2,(a4)
 subq.w #2,a4
 dbra d6,2b
 lea 160(a1),a1
 lea 480(a2),a2
 lea -480(a3),a3
 lea -160(a4),a4
 dbra d7,1b
 lea neon,a0
 lea neontex,a1
 bsr expand
 lea sponge,a0
 lea templetex,a1
expand:
 moveq #3,d7
1:
 move.l a0,a2
 move.w #8191,d6
2:
 move.b (a2),(a1)+
 move.b (a2)+,(a1)+
 dbra d6,2b
 dbra d7,1b
 rts
draw:
 move.w kind(pc),d0
 move.w local(pc),d7
 lea sine(pc),a5
 lea chunky,a2
 tst.w d0
 beq dawn
 cmp.w #7,d0
 beq dawn
 cmp.w #2,d0
 beq tunnel
 cmp.w #3,d0
 beq tunnel
 cmp.w #5,d0
 beq streets
 cmp.w #6,d0
 beq crystal
 move.l back(pc),a0
 lea 4*PLANE(a0),a0
 move.l #0x01000000,0x40(a6)
 clr.w 0x66(a6)
 move.l a0,0x54(a6)
 move.w #256*64+16,0x58(a6)
 tst.w 2(a6)
1:
 bsr poll
 btst #6,2(a6)
 bne 1b
 bra embellish
copy:
 move.w #127,d0
1:
 .rept 16
 move.l (a0)+,(a2)+
 .endr
 bsr poll
 dbra d0,1b
 rts
| Six planes, four chunky samples per byte. Blitter doubles the rows.
convert:
 lea chunky,a0
 lea lookup,a1
 move.l back(pc),a2
 lea PLANE(a2),a3
 lea PLANE(a3),a4
 lea PLANE(a4),a5
 moveq #63,d7
1:
 .rept 4
 .rept 8
 move.w (a0)+,d0
 move.l (a1,d0.w*8),d2
 move.w 4(a1,d0.w*8),d3
 lsl.l #4,d2
 lsl.w #4,d3
 move.w (a0)+,d0
 or.l (a1,d0.w*8),d2
 or.w 4(a1,d0.w*8),d3
 move.b d2,(a5)+
 lsr.w #8,d2
 move.b d2,(a4)+
 swap d2
 move.b d2,(a3)+
 lsr.w #8,d2
 move.b d2,(a2)+
 move.b d3,8191(a5)
 lsr.w #8,d3
 move.b d3,4095(a5)
 .endr
 .endr
 lea 32(a2),a2
 lea 32(a3),a3
 lea 32(a4),a4
 lea 32(a5),a5
 bsr poll
 dbra d7,1b
 move.l back(pc),a0
 move.l #0x09f00000,0x40(a6)
 move.l #-1,0x44(a6)
 move.l a0,0x50(a6)
 lea 32(a0),a1
 move.l a1,0x54(a6)
 move.w #32,0x64(a6)
 move.w #32,0x66(a6)
 move.w #384*64+16,0x58(a6)
 tst.w 2(a6)
2:
 bsr poll
 btst #6,2(a6)
 bne 2b
 rts
tunnel:
 lea neontex+32768,a1
 cmp.w #2,d0
 beq 1f
 lea templetex+32768,a1
1:
 move.w d7,d0
 lsr.w #1,d0
 and.w #255,d0
 move.w (a5,d0.w*2),d1
 asr.w #3,d1
 add.w #16,d1
 move.w 128(a5,d0.w*2),d2
 asr.w #4,d2
 add.w #12,d2
 mulu.w #160,d2
 add.w d2,d1
 lea map,a0
 lea (a0,d1.w*2),a0
 move.w d7,d6
 mulu.w #213,d6
 neg.w d6
 move.w d7,d0
 lsr.w #2,d0
 move.w d7,d4
 lsr.w #1,d4
 and.w #255,d4
 move.w (a5,d4.w*2),d4
 asr.w #3,d4
 add.w d0,d4
 clr.b d6
 moveq #63,d7
2:
 moveq #7,d5
3:
 .rept 16
 move.w (a0)+,d0
 add.b d4,d0
 add.w d6,d0
 move.b (a1,d0.w),(a2)+
 .endr
 dbra d5,3b
 lea 64(a0),a0
 bsr poll
 dbra d7,2b
 bra convert
.include "horizon.s"
.include "scroll.s"
.include "points.s"
