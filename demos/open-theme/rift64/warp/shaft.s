| t in eighth-turns * 2^20, wrapped at a quarter turn.
| w(t) = 7 sin(4t)+8 cos(8t)+6 cos(32t) sampled at 4096 steps.
.equ facets,fields+3*IMG
.equ depth,facets+32776
.equ stripe,depth+16400
.equ ribs,stripe+8200
tables:
 lea facets,a1
 lea waves,a2
 moveq #0,d4
1:
 move.w d4,d1
 add.w #1024,d1
 and.w #4095,d1
 move.l (a2,d1.w*4),d0
 product #146801
 add.l #901775,d0
 move.l d0,(a1)+
 move.w d4,d1
 add.w d1,d1
 add.w #1024,d1
 and.w #4095,d1
 move.l (a2,d1.w*4),d0
 lsl.l #3,d0
 move.l (a2,d4.w*4),d1
 muls.l #7,d1
 add.l d1,d0
 move.w d4,d1
 lsl.w #3,d1
 add.w #1024,d1
 and.w #4095,d1
 move.l (a2,d1.w*4),d1
 muls.l #6,d1
 add.l d1,d0
 move.l d0,(a1)+
 addq.w #1,d4
 cmp.w #4096,d4
 bls 1b
 lea depth,a1
 move.l #Q,d4
 move.w #3328,d5
1:
 move.l d4,d0
 bsr ln
 product #2569011
 move.l d0,(a1)+
 add.l #8192,d4
 dbra d5,1b
 lea stripe,a1
 moveq #0,d4
 move.w #2048,d5
1:
 move.l d4,d0
 muls.l #9,d0
 bsr sinus
 muls.l #6,d0
 move.l d0,(a1)+
 add.l #4096,d4
 dbra d5,1b
 lea ribs,a1
 moveq #0,d4
 move.w #1024,d5
1:
 move.l d4,d0
 moveq #0,d3
2:
 cmp.l #83886,d0
 blo.s 3f
 sub.l #83886,d0
 addq.w #1,d3
 bra 2b
3:
 move.w d3,-(sp)
 product #13107200
 lea exppoly(pc),a0
 moveq #5,d3
 bsr poly
 move.w (sp)+,d3
 bra.s 3f
2:
 product #50160
3:
 dbra d3,2b
 move.l d0,(a1)+
 add.l #512,d4
 dbra d5,1b
 rts
shaft2:
 add.l A(a6),d0
 product #5340354
 and.l #8*Q-1,d0
 move.l d0,d4
 move.l d0,d1
 lsr.l #8,d1
 and.w #-8,d1
 lea facets,a0
 adda.w d1,a0
 and.l #2047,d0
 move.l (a0),d1
 move.l 8(a0),d2
 sub.l d1,d2
 muls.w d2,d0
 asr.l #8,d0
 asr.l #3,d0
 add.l d1,d0
 move.l d0,d5
 product R(a6)
 and.l #0xfffffff,d0
 cmp.l #6*Q,d0
 bge.s 1f
 moveq #63,d0
 rts
1:
 move.l a0,a1
 move.l d0,d1
 lsr.l #8,d1
 lsr.l #6,d1
 and.w #-4,d1
 lea depth,a0
 adda.w d1,a0
 move.l (a0)+,d1
 move.l (a0),d2
 sub.l d1,d2
 swap d0
 clr.w d0
 swap d0
 muls.l d2,d0
 swap d0
 and.l #65535,d0
 add.l d1,d0
 move.l d0,d3
 and.l #Q-1,d0
 move.l d0,d2
 cmp.l #Q/2,d0
 blo.s 2f
 neg.l d0
 add.l #Q,d0
2:
 move.l d4,d1
 and.l #Q-1,d1
 cmp.l #Q/2,d1
 blo.s 3f
 neg.l d1
 add.l #Q,d1
3:
 cmp.l #Q/2-91226,d1
 bls.s 4f
 cmp.l #241172,d2
 bls.s 4f
 cmp.l #838861,d2
 bhs.s 4f
 move.l d5,d0
 sub.l #901775,d0
 muls.l #74898286,d1:d0
 move.w d1,d0
 swap d0
 asr.l #4,d0
 moveq #-64,d5
 bra.s phase
4:
 cmp.l #39846,d0
 blo.s 5f
 cmp.l #27263,d1
 bhs.s 6f
5:
 move.l d1,d0
 lsl.l #2,d0
 moveq #-128,d5
 bra.s phase
6:
 move.l d4,d5
 and.l #2*Q-1,d5
 cmp.l #241229,d5
 blo.s 7f
 cmp.l #2*Q-241229,d5
 blo.s walls
7:
 move.l d1,d0
 muls.l #22,d0
 moveq #64,d5
phase:
 muls.l #28,d3
 add.l d3,d0
 byte0
 add.b d5,d0
 rts
walls:
 move.l #5*Q,d5
 cmp.l #83886,d0
 bhs.s 1f
 add.l #9*Q,d5
1:
 sub.l #419430,d2
 bpl.s 2f
 neg.l d2
2:
 cmp.l #20972,d2
 bhs.s 3f
 add.l #7*Q,d5
3:
 cmp.l #83886,d1
 bhs.s 1f
 add.l #11*Q,d5
1:
 cmp.l #335544,d1
 bhs.s 1f
 move.l d1,d0
 lsr.l #7,d0
 and.w #-4,d0
 lea ribs,a0
 adda.w d0,a0
 and.l #511,d1
 move.l (a0)+,d0
 add.l d0,d5
 move.l (a0),d2
 sub.l d0,d2
 muls.l d1,d2
 asr.l #8,d2
 asr.l #1,d2
 add.l d2,d5
1:
 move.l d3,d0
 lsr.l #8,d0
 lsr.w #2,d0
 and.w #-4,d0
 lea stripe,a0
 adda.w d0,a0
 and.l #4095,d3
 move.l (a0)+,d0
 add.l d0,d5
 move.l (a0),d2
 sub.l d0,d2
 muls.l d3,d2
 asr.l #8,d2
 asr.l #4,d2
 add.l d2,d5
 and.l #2047,d4
 move.l 4(a1),d0
 add.l d0,d5
 move.l 12(a1),d2
 sub.l d0,d2
 muls.l d4,d2
 asr.l #8,d2
 asr.l #3,d2
 add.l d2,d5
 move.l d5,d0
 round0
 bpl.s 4f
 moveq #0,d0
4:
 rts
