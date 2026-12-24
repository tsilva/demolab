| Rotate the knot about two axes, then project its vertices. The rotating
| trail queue leaves four simultaneous exposures on screen.
particles:
 moveq #0,d0
 move.w ticks(pc),d0
 divu.w #TRAILS,d0
 swap d0
 mulu.w #PLANE,d0
 lea trail,a0
 adda.l d0,a0
.ifndef WARP
 move.l a0,0x54(a6)
 move.l #0x01000000,0x40(a6)
 clr.w 0x66(a6)
 move.w #208*64+24,0x58(a6)
.endif
.ifdef TURBO
 add.l #PLANE*(TRAILS-3)+16*48,d0
.else
 add.l #PLANE*(TRAILS-3)+16*48+4,d0
.endif
 cmp.l #TRAILS*PLANE,d0
 blo 1f
 sub.l #TRAILS*PLANE,d0
1:
 lea trail,a1
 adda.l d0,a1
 move.l a1,tailptr
 lea sine(pc),a1
 move.w local(pc),d0
 and.w #255,d0
 move.w (a1,d0.w*2),d4
 add.b #64,d0
 move.w (a1,d0.w*2),d5
 add.b d0,d0
 move.w (a1,d0.w*2),d6
 add.b #64,d0
 move.w (a1,d0.w*2),d7
 lea knot(pc),a1
.ifdef COMPACT
 lea perspective+256,a2
.else
 lea perspective+256(pc),a2
.endif
 lea knot+300*3(pc),a3
 lea 104*48+24(a0),a0
.ifndef WARP
2:
 btst #6,2(a6)
 bne 2b
.endif
3:
 move.b (a1)+,d0
 ext.w d0
 move.b (a1)+,d1
 ext.w d1
 move.w d0,d2
 move.w d1,d3
 muls.w d5,d0
 muls.w d4,d1
 sub.w d1,d0
 asr.w #7,d0
 muls.w d4,d2
 muls.w d5,d3
 add.w d3,d2
 asr.w #7,d2
 move.b (a1)+,d1
 ext.w d1
 move.w d1,d3
 muls.w d7,d1
 muls.w d6,d3
 move.w d0,a4
 move.w d2,d0
 muls.w d6,d2
 muls.w d7,d0
 add.w d1,d2
 asr.w #7,d2
 move.w (a2,d2.w*2),d1
 sub.w d3,d0
 muls.w d1,d0
 asr.l #8,d0
 asr.l #7,d0
 muls.w #48,d0
 move.w a4,d3
 muls.w d1,d3
 asr.l #8,d3
 move.w d3,d2
 asr.w #3,d3
 add.w d3,d0
 and.l #7,d2
 bfset (a0,d0.w){d2:#2}
 bfset 48(a0,d0.w){d2:#2}
 cmpa.l a3,a1
 blo 3b
 rts
.ifdef WARP
waitblit:
 btst #6,2(a6)
 bne.s waitblit
 rts
erase:
 moveq #0,d0
 move.w ticks(pc),d0
 addq.w #1,d0
 divu.w #6,d0
 swap d0
 mulu.w #PLANE,d0
 lea trail,a0
 adda.l d0,a0
 move.l a0,0x54(a6)
 move.l #0x01000000,0x40(a6)
 clr.w 0x66(a6)
 move.w #208*64+24,0x58(a6)
 rts
.endif
