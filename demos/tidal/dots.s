| One transparent sixth bitplane. Coordinates have a two-byte guard at both edges.
dots:
 move.l front(pc),a0
 lea 2(a0),a0
 lea sine(pc),a1
 lea shapes(pc),a2
 move.w ticks(pc),d6
 move.w kind(pc),d0
 cmp.w #4,d0
 beq zoom
 cmp.w #5,d0
 beq cloud
 cmp.w #6,d0
 beq wave
 cmp.w #7,d0
 beq torus
 cmp.w #3,d0
 beq fighter
 cmp.w #2,d0
 beq rain
| Drifting embers
 moveq #95,d7
1:
 moveq #0,d0
 move.b (a2)+,d0
 add.w d6,d0
 and.w #255,d0
 move.w (a1,d0.w*2),d1
 asr.w #3,d1
 moveq #0,d0
 move.b (a2)+,d0
 add.w #32,d0
 add.w d1,d0
 move.w d7,d1
 mulu.w #53,d1
 move.w d6,d2
 lsr.w #1,d2
 sub.w d2,d1
 and.w #255,d1
 cmp.w #191,d1
 bhi 2f
 bsr point
2:
 dbra d7,1b
 rts
rain:
 moveq #109,d7
1:
 move.w d7,d0
 mulu.w #71,d0
 add.w d6,d0
 and.w #511,d0
 cmp.w #305,d0
 bhi 2f
 move.w d7,d1
 mulu.w #61,d1
 moveq #3,d2
 and.w d7,d2
 addq.w #2,d2
 mulu.w d6,d2
 add.w d2,d1
 and.w #255,d1
 cmp.w #186,d1
 bhi 2f
 bsr point
 bset d0,44(a3)
 bset d0,88(a3)
 bset d0,132(a3)
2:
 dbra d7,1b
 rts
fighter:
 move.w #149,d7
1:
 move.w d7,d1
 mulu.w #43,d1
 and.w #255,d1
 cmp.w #191,d1
 bhi 2f
 move.w d7,d0
 mulu.w #137,d0
 move.w d7,d2
 and.w #7,d2
 addq.w #2,d2
 mulu.w d6,d2
 tst.b phase
 beq 3f
 neg.w d2
3:
 sub.w d2,d0
 and.w #511,d0
 cmp.w #311,d0
 bhi 2f
 bsr point
 btst #1,d7
 beq 2f
 or.b #0x7e,(a3)
2:
 dbra d7,1b
 rts
point:
 mulu.w #44,d1
 lea (a0,d1.w),a3
 move.w d0,d1
 lsr.w #3,d1
 adda.w d1,a3
 not.w d0
 bset d0,(a3)
 rts
zoom:
 move.w #159,d7
 add.w d6,d6
1:
 move.w d7,d2
 mulu.w #73,d2
 add.w d6,d2
 and.w #255,d2
 mulu.w d2,d2
 lsr.w #8,d2
 add.w #26,d2
 move.b (a2)+,d0
 ext.w d0
 muls.w d2,d0
 asr.w #7,d0
 add.w #152,d0
 move.b (a2)+,d1
 ext.w d1
 muls.w d2,d1
 asr.w #7,d1
 add.w #96,d1
 cmp.w #309,d0
 bhi 2f
 cmp.w #190,d1
 bhi 2f
 bsr point
 cmp.w #94,d2
 blo 2f
 bset d0,44(a3)
2:
 dbra d7,1b
 rts
wave:
 move.w #12,d7
1:
 move.w #22,d5
 move.w d7,d4
 lsl.w #3,d4
 add.w d6,d4
 move.w d7,d3
 mulu.w #7,d3
 add.w #52,d3
2:
 add.w #12,d4
 and.w #255,d4
 move.w (a1,d4.w*2),d1
 asr.w #2,d1
 add.w d3,d1
 move.w d5,d0
 mulu.w #13,d0
 add.w #8,d0
 move.w d7,d2
 lsl.w #4,d2
 sub.w d6,d2
 and.w #255,d2
 move.w (a1,d2.w*2),d2
 asr.w #4,d2
 add.w d2,d0
 bsr point
 bset d0,44(a3)
 dbra d5,2b
 dbra d7,1b
 rts
torus:
 lea 864(a2),a2
cloud:
 lea 320(a2),a2
 and.w #255,d6
 move.w (a1,d6.w*2),d4
 move.w d6,d0
 add.w #64,d0
 and.w #255,d0
 move.w (a1,d0.w*2),d5
 add.w d6,d6
 and.w #255,d6
 move.w (a1,d6.w*2),d3
 add.w #64,d6
 and.w #255,d6
 move.w (a1,d6.w*2),d6
 move.w #287,d7
1:
 move.b (a2)+,d0
 ext.w d0
 move.b (a2)+,d1
 ext.w d1
 move.b (a2)+,d2
 ext.w d2
 muls.w d5,d0
 muls.w d4,d2
 add.w d2,d0
 asr.w #7,d0
 move.w d0,d2
 muls.w d6,d0
 muls.w d3,d2
 move.w d1,a4
 muls.w d3,d1
 sub.w d1,d0
 move.w a4,d1
 muls.w d6,d1
 add.w d2,d1
 asr.w #7,d0
 asr.w #7,d1
 add.w #152,d0
 add.w #96,d1
 bsr point
 bset d0,44(a3)
 subq.w #1,d0
 bset d0,(a3)
 dbra d7,1b
 rts
shapes: .incbin "shapes.bin"
