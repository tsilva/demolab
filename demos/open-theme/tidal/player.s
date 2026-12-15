| One tick per VBlank, six ticks per tracker row.
music:
 lea player(pc),a4
 lea 0xa0(a6),a3
 move.w (a4),d0
 bne envelope
 move.w 2(a4),d0
 lea score,a0
 adda.w d0,a0
 addq.w #4,2(a4)
 moveq #0,d6
 moveq #3,d7
1:
 lsl.w #1,d6
 tst.b 0(a0,d7.w)
 beq 2f
 addq.w #1,d6
2:
 dbra d7,1b
 move.w d6,0x96(a6)
 bsr delayscan
 lea samples,a1
 lea periods(pc),a2
 moveq #0,d0
 move.b (a0)+,d0
 beq nodrum
 subq.w #1,d0
 lsl.w #3,d0
 lea drums(pc,d0.w),a5
 move.l a1,d1
 moveq #0,d2
 move.w (a5)+,d2
 add.l d2,d1
 move.l d1,(a3)
 move.w (a5)+,4(a3)
 move.w (a5)+,6(a3)
 move.w (a5)+,4(a4)
nodrum:
 moveq #0,d0
 move.b (a0)+,d0
 beq nobass
 lea 4480(a1),a5
 move.l a5,16(a3)
 move.w #64,20(a3)
 move.w (a2,d0.w*2),22(a3)
 move.w #40,6(a4)
nobass:
 moveq #0,d0
 move.b (a0)+,d0
 beq nopad
 move.w d0,d1
 and.w #192,d1
 lsl.w #4,d1
 lea 4608(a1,d1.w),a5
 move.l a5,32(a3)
 move.w #512,36(a3)
 and.w #63,d0
 move.w (a2,d0.w*2),38(a3)
 move.w #39,8(a4)
nopad:
 moveq #0,d0
 move.b (a0),d0
 beq nolead
 move.w d0,d1
 and.w #64,d1
 lea 7680(a1,d1.w),a5
 move.l a5,48(a3)
 move.w #32,52(a3)
 and.w #63,d0
 move.w (a2,d0.w*2),54(a3)
 move.w #36,10(a4)
nolead:
 or.w #0x8000,d6
 move.w d6,0x96(a6)
 bsr delayscan
 lea silence(pc),a5
 move.l a5,(a3)
 move.w #2,4(a3)
envelope:
 addq.w #1,(a4)
 cmp.w #6,(a4)
 bne 1f
 clr.w (a4)
1:
 move.w 4(a4),8(a3)
 move.w 6(a4),24(a3)
 move.w 8(a4),40(a3)
 move.w 10(a4),56(a3)
 tst.w 6(a4)
 beq 2f
 subq.w #1,6(a4)
2:
 tst.w 10(a4)
 beq 3f
 subq.w #2,10(a4)
3:
 move.w ticks(pc),d0
 and.w #3,d0
 bne 4f
 tst.w 8(a4)
 beq 4f
 subq.w #1,8(a4)
4:
 rts
delayscan:
 moveq #8,d2
1:
 move.b 6(a6),d1
2:
 cmp.b 6(a6),d1
 beq 2b
 dbra d2,1b
 rts
player: .space 12
silence: .long 0
drums: .word 0,1152,256,61,2304,768,256,54,3840,320,228,27
periods: .incbin "periods.bin"
