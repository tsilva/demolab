.include "music.inc"
| Advance exactly 2,048 eighth-beat rows in 6,000 PAL fields.
music:
 lea voices(pc),a4
 lea 0xa0(a6),a3
 cmp.w #375,accum
 blo .env
 sub.w #375,accum
 move.w cursor(pc),d0
 cmp.w #8192,d0
 bhs .env
 lea song,a0
 adda.w d0,a0
 addq.w #4,cursor
 moveq #0,d6
 moveq #3,d7
1:
 lsl.w #1,d6
 tst.b (a0,d7.w)
 beq 2f
 addq.w #1,d6
2:
 dbra d7,1b
 tst.w d6
 beq .env
 move.w d6,0x96(a6)
 bsr delay
 lea instruments,a1
 lea SAMPLEOFF(a1),a2
 moveq #3,d7
3:
 moveq #0,d0
 move.b (a0)+,d0
 beq 4f
 mulu.w #10,d0
 lea (a1,d0.w),a5
 move.w (a5)+,d1
 lea (a2,d1.w),a5
 move.l a5,(a3)
 lea 2(a1,d0.w),a5
 move.l (a5)+,4(a3)
 move.w (a5)+,(a4)
 clr.w 2(a4)
4:
 lea 16(a3),a3
 addq.w #4,a4
 dbra d7,3b
 or.w #0x8000,d6
 move.w d6,0x96(a6)
 bsr delay
 tst.b voices+1
 bne 9f
 lea silence(pc),a5
 move.l a5,0xa0(a6)
 move.w #2,0xa4(a6)
9:
 lea voices(pc),a4
 lea 0xa0(a6),a3
.env:
 add.w #128,accum
 moveq #3,d7
1:
 moveq #0,d0
 move.b (a4),d0
 move.w 2(a4),d1
 addq.w #1,2(a4)
 move.b 1(a4),d2
 beq 6f
 cmp.b #3,d2
 beq 3f
 cmp.b #5,d2
 bne 9f
 lsr.w #1,d1
 bra 5f
9:
 cmp.b #4,d2
 beq 4f
 cmp.b #1,d2
 bne 2f
 mulu.w #7,d1
 bra 5f
2:
 cmp.w #18,d1
 blo 8f
 moveq #18,d1
8:
 add.w d1,d1
 bra 5f
3:
 cmp.w #18,d1
 bhs 6f
 addq.w #2,d1
 mulu.w d1,d0
 divu.w #20,d0
 bra 6f
4:
 cmp.w #12,d1
 blo 5f
 moveq #12,d1
5:
 sub.w d1,d0
 bpl 6f
 moveq #0,d0
6:
 move.w #6000,d3
 sub.w ticks(pc),d3
 cmp.w #140,d3
 bhs 7f
 mulu.w d3,d0
 divu.w #140,d0
7:
 move.w d0,8(a3)
 lea 16(a3),a3
 addq.w #4,a4
 dbra d7,1b
 rts
delay:
 moveq #8,d2
1:
 move.b 6(a6),d1
2:
 cmp.b 6(a6),d1
 beq 2b
 dbra d2,1b
 rts
accum: .word 375
cursor: .word 0
voices: .space 16
silence: .long 0
