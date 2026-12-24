| Eight DMA channels, six sparks per channel. A sprite gets a fresh start
| and end position as soon as its predecessor has finished scanning out.
sparks:
 cmp.w #2,kind
 bhi 9f
 move.l back(pc),a0
 lea 3072(a0),a0
 lea sine(pc),a1
 moveq #7,d7
 move.w ticks(pc),d5
 moveq #0,d6
1:
 moveq #5,d4
 move.w #80,d3
2:
 move.w d6,d1
 mulu.w #77,d1
 add.w d5,d1
 and.w #255,d1
 move.w (a1,d1.w*2),d0
 asr.w #4,d0
 add.w #9,d0
 add.w d3,d0
 move.w d0,d2
 lsl.w #8,d0
 addq.w #3,d2
 lsl.w #8,d2
 move.w d6,d1
 mulu.w #103,d1
 sub.w d5,d1
 btst #0,d7
 beq 3f
 sub.w d5,d1
3:
 tst.w kind
 beq 4f
 sub.w d5,d1
 cmp.w #2,kind
 bne 4f
 sub.w d5,d1
 sub.w d5,d1
4:
 and.w #255,d1
 add.w #156,d1
 lsr.w #1,d1
 bcc 5f
 addq.w #1,d2
5:
 move.b d1,d0
 move.w d0,(a0)+
 move.w d2,(a0)+
 clr.l (a0)+
 move.l #0x20000000,(a0)+
 clr.l (a0)+
 btst #0,d7
 beq 6f
 move.l #0x40002000,-8(a0)
 cmp.w #2,kind
 bne 6f
 move.l #0x7f003000,-8(a0)
6:
 add.w #29,d3
 addq.w #1,d6
 dbra d4,2b
 clr.l (a0)+
 dbra d7,1b
9:
 rts
