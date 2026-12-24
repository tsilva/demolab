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
 move.w kind(pc),d2
 beq.s 1f
 cmp.w #1,d2
 beq.s 2f
 add.w d5,d5
 add.w ticks(pc),d5
2:
 add.w ticks(pc),d5
1:
 neg.w d5
 moveq #0,d6
 moveq #0,d4
 move.b ticks+1(pc),d4
1:
 move.l #0x20000000,a2
 move.l d6,d1
 add.w d5,d1
 btst #0,d7
 beq.s 4f
 sub.w ticks(pc),d1
 move.l #0x40002000,a2
 cmp.w #2,kind
 bne.s 4f
 move.l #0x7f003000,a2
4:
 move.w #89*256,d3
 moveq #5,d2
2:
 move.w (a1,d4.w*2),d0
 asr.w #4,d0
 lsl.w #8,d0
 add.w d3,d0
 move.w d1,d6
 and.w #255,d6
 add.w #156,d6
 lsr.w #1,d6
 move.b d6,d0
 move.w d0,(a0)+
 clr.b d0
 moveq #0,d6
 addx.w d6,d0
 add.w #768,d0
 move.w d0,(a0)+
 clr.l (a0)+
 move.l a2,(a0)+
 clr.l (a0)+
 add.b #77,d4
 add.w #103,d1
 add.w #29*256,d3
 dbra d2,2b
 clr.l (a0)+
 sub.w d5,d1
 btst #0,d7
 beq.s 5f
 add.w ticks(pc),d1
5:
 move.w d1,d6
 dbra d7,1b
9:
 rts
