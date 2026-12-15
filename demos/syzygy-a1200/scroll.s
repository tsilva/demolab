| Rotate the central corridor around the optical axis. The near buildings
| are drawn in perspective into a fresh texture each frame, prior to roll.
streets:
 bsr cityscape
 lea chunky,a2
 lea sine(pc),a5
 move.w local(pc),d7
 move.w d7,d0
 and.w #255,d0
 move.w (a5,d0.w*2),d1
 asr.w #4,d1
 cmp.w #259,d7
 blo 3f
 move.w d7,d0
 sub.w #259,d0
 cmp.w #128,d0
 blo 1f
 move.w #128,d0
1:
 add.w d0,d1
 cmp.w #562,d7
 blo 3f
 move.w d7,d0
 sub.w #562,d0
 cmp.w #128,d0
 blo 2f
 move.w #128,d0
2:
 add.w d0,d1
3:
 and.w #255,d1
 move.w d7,d0
 and.w #255,d0
 move.w (a5,d0.w*2),d2
 asr.w #2,d2
 add.w #183,d2
 move.w (a5,d1.w*2),d3
 move.w 128(a5,d1.w*2),d4
 muls.w d2,d3
 asr.w #7,d3
 muls.w d2,d4
 asr.w #7,d4
 move.w #32768,d5
 move.w d5,d6
 move.w d4,d1
 lsl.w #6,d1
 sub.w d1,d5
 asr.w #1,d1
 sub.w d1,d6
 move.w d3,d1
 lsl.w #6,d1
 sub.w d1,d6
 asr.w #1,d1
 add.w d1,d5
 move.w (a5,d0.w*2),d1
 lsl.w #3,d1
 add.w d1,d5
 move.w 128(a5,d0.w*2),d1
 lsl.w #3,d1
 add.w d1,d6
 lea streettex+32768,a0
 moveq #63,d7
4:
 move.w d7,-(sp)
 move.w d5,d0
 move.w d6,d1
 moveq #7,d7
 move.w d7,a4
5:
 .rept 16
 move.w d0,d2
 lsr.w #8,d2
 move.w d1,d7
 move.b d2,d7
 eor.w #0x8000,d7
 move.b (a0,d7.w),(a2)+
 add.w d4,d0
 add.w d3,d1
 .endr
 move.w a4,d7
 subq.w #1,d7
 move.w d7,a4
 bpl 5b
 move.w (sp)+,d7
 sub.w d3,d5
 add.w d4,d6
 bsr poll
 dbra d7,4b
 bsr convert
 rts
crystal:
 lea halo,a0
 bsr copy
 lea chunky+128*6+38,a2
 lea body,a0
 lea surface,a1
 move.w d7,d6
 lsr.w #1,d6
 and.w #127,d6
 moveq #51,d7
1:
 moveq #51,d5
2:
 move.w (a0)+,d0
 bmi 3f
 move.w d0,d1
 add.w d4,d0
 eor.w d0,d1
 and.w #0xff80,d1
 eor.w d1,d0
 move.w d0,d1
 lsr.w #1,d1
 and.w #0xffc0,d1
 btst #6,d0
 beq 5f
 not.w d0
5:
 and.w #63,d0
 or.w d1,d0
 move.b (a1,d0.w),(a2)
3:
 addq.w #1,a2
 dbra d5,2b
 lea 76(a2),a2
 bsr poll
 dbra d7,1b
 bsr convert
 rts
cityscape:
 lea skyline,a0
 lea streettex+64*256+64,a1
 moveq #127,d7
1:
 .rept 32
 move.l (a0)+,(a1)+
 .endr
 lea 128(a1),a1
 bsr poll
 dbra d7,1b
| Project four nearer tower faces into the street. The camera rolls
| after projection so these towers stay aligned with the distant ones.
 moveq #3,d7
tower:
 move.w d7,d0
 mulu.w #37,d0
 add.w local(pc),d0
 and.w #127,d0
 neg.w d0
 add.w #135,d0
 move.l #2760,d1
 divu.w d0,d1
 cmp.w #69,d1
 bhi nexttower
 move.w d1,d6
 lsr.w #1,d6
 move.w #128,d2
 btst #0,d7
 beq 2f
 sub.w d1,d2
 sub.w d6,d2
 bra 3f
2:
 add.w d1,d2
3:
 lea streettex+32768,a0
 adda.w d2,a0
 move.w d1,d0
 btst #1,d7
 bne 4f
 lsr.w #1,d0
4:
 move.w d0,d2
 lsl.w #8,d2
 ext.l d2
 suba.l d2,a0
 add.w d1,d0
 moveq #48,d3
 btst #1,d7
 beq 5f
 moveq #56,d3
5:
 move.w d3,d4
 addq.w #6,d4
 move.w d0,d5
| The near plane has a face and a recessed strip, separated by a lit edge.
 move.w d6,d1
 lsr.w #2,d1
 btst #0,d7
 beq 7f
 neg.w d1
 add.w d6,d1
7:
 move.w d1,a3
row:
 move.l a0,a1
 move.w d6,d2
col:
 move.b d3,(a1)
 cmp.w d5,d0
 beq edge
 tst.w d2
 beq edge
 cmp.w d6,d2
 beq edge
 cmp.w a3,d2
 beq seam
 blo 8f
 addq.b #1,(a1)
8:
 btst #0,d0
 bne dim
 move.w d2,d1
 mulu.w #77,d1
 eor.w d0,d1
 and.w #6,d1
 bne dim
 addq.b #3,(a1)
 bra dim
seam:
 addq.b #3,(a1)
 bra dim
edge:
 move.b d4,(a1)
dim:
 addq.w #1,a1
 dbra d2,col
 lea 256(a0),a0
 btst #1,d0
 bne 6f
 bsr poll
6:
 dbra d0,row
nexttower:
 dbra d7,tower
 rts
