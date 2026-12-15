| Solar transit. The horizon, rays, reflected ocean and moving gorge use
| separate row coordinates. All arithmetic here is integer.
dawn:
 moveq #0,d1
 move.w d7,d1
 cmp.w #7,d0
 beq 1f
 cmp.w #562,d1
 blo 2f
 move.w #562,d1
2:
 divu.w #24,d1
 add.w #16,d1
 bra 3f
1:
 divu.w #27,d1
 neg.w d1
 add.w #44,d1
3:
 lsl.w #7,d1
 lea sky,a0
 adda.w d1,a0
 bsr copy
 lea chunky,a2
 cmp.w #7,kind
 beq reflection
 lea mountains,a1
 moveq #0,d6
landrow:
 move.w d6,d0
 add.w d0,d0
 add.w d7,d0
 and.w #255,d0
 move.w (a5,d0.w*2),d1
 asr.w #6,d1
 add.w d6,d1
 bpl 1f
 moveq #0,d1
1:
 cmp.w #63,d1
 blo 2f
 moveq #63,d1
2:
 lsl.w #7,d1
 lea (a1,d1.w),a0
 move.w d6,d0
 lsl.w #2,d0
 add.w d7,d0
 and.w #255,d0
 move.w (a5,d0.w*2),d0
 asr.w #5,d0
 move.w d0,d2
 bpl 4f
 neg.w d2
 adda.w d2,a0
 bra 5f
4:
 adda.w d2,a2
5:
 moveq #127,d5
 sub.w d2,d5
6:
 move.b (a0)+,d1
 beq 7f
 move.b d1,(a2)
7:
 addq.w #1,a2
 dbra d5,6b
 tst.w d0
 bpl 8f
 adda.w d2,a2
8:
 bsr poll
 addq.w #1,d6
 cmp.w #64,d6
 blo landrow
 bra label
reflection:
 lea 38*128(a2),a2
 moveq #0,d6
1:
 move.w d6,d0
 mulu.w #25,d0
 add.w d7,d0
 add.w d7,d0
 and.w #255,d0
 move.w (a5,d0.w*2),d1
 asr.w #6,d1
 addq.w #2,d1
 add.w d6,d1
 lsl.w #7,d1
 lea water,a0
 adda.w d1,a0
 move.w 128(a5,d0.w*2),d0
 asr.w #4,d0
 subq.w #4,d0
 and.w #127,d0
 moveq #127,d5
2:
 move.b (a0,d0.w),(a2)+
 addq.w #1,d0
 and.w #127,d0
 dbra d5,2b
 bsr poll
 addq.w #1,d6
 cmp.w #26,d6
 blo 1b
label:
 bsr convert
 move.l back(pc),a0
 lea 5*PLANE(a0),a0
 move.w local(pc),d0
 cmp.w #7,kind
 beq 1f
 cmp.w #196,d0
 blo 3f
 cmp.w #639,d0
 bhi 3f
 lea 86*32(a0),a0
 bra 2f
1:
 cmp.w #385,d0
 blo 3f
 lea 56*32(a0),a0
2:
 lea -32(a0),a3
 lea outline,a4
 moveq #111,d2
5:
 move.l (a4)+,d1
 and.l d1,-5*PLANE(a3)
 and.l d1,-4*PLANE(a3)
 and.l d1,-3*PLANE(a3)
 and.l d1,-2*PLANE(a3)
 and.l d1,-PLANE(a3)
 and.l d1,(a3)+
 dbra d2,5b
 lea letters,a1
 moveq #95,d2
4:
 move.l (a1)+,d1
 or.l d1,-5*PLANE(a0)
 or.l d1,-4*PLANE(a0)
 or.l d1,-3*PLANE(a0)
 or.l d1,-2*PLANE(a0)
 or.l d1,-PLANE(a0)
 or.l d1,(a0)+
 dbra d2,4b
3:
 cmp.w #5700,ticks
 blo 6f
 rts
6:
 bra stars
