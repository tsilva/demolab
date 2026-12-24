| Rebuild the display tables in the free tail of the work area.
.equ shift,pcm+393216+TABLEPAD
.equ sections,shift+384
.equ perspective,sections+512
.equ inks,perspective+512
.equ fades,inks+3072
colors: .incbin "compact/colors.bin"
.balign 2
smalltables:
.ifdef TURBO
 lea wideshift,a1
 moveq #0,d0
1:
 move.w d0,d1
 sub.w #16,d1
 asr.w #6,d1
 lsl.w #3,d1
 move.w d1,(a1)+
 moveq #79,d1
 sub.w d0,d1
 move.w d1,d2
 and.w #48,d2
 lsl.w #6,d2
 and.w #15,d1
 or.w d2,d1
 mulu.w #17,d1
 move.w d1,(a1)+
 addq.w #1,d0
 cmp.w #96,d0
 blo 1b
.endif
 lea shift,a1
 moveq #0,d0
1:
 move.w d0,d1
.ifdef FAST
 asr.w #5,d1
 lsl.w #2,d1
 move.w d1,(a1)+
 moveq #47,d1
 sub.w d0,d1
 move.w d1,d2
 and.w #16,d2
 lsl.w #6,d2
 and.w #15,d1
 or.w d2,d1
.else
 lsr.w #4,d1
 subq.w #1,d1
 add.w d1,d1
 move.w d1,(a1)+
 move.w d0,d1
 not.w d1
 and.w #15,d1
.endif
 mulu.w #17,d1
 move.w d1,(a1)+
 addq.w #1,d0
 cmp.w #96,d0
 blo 1b
 moveq #0,d1
 moveq #-1,d0
1:
 move.w d1,d2
 lsr.w #8,d2
 move.w d2,(a1)+
 add.w #207,d1
 subq.b #1,d0
 bcc 1b
 moveq #112,d0
.ifdef FAST
 moveq #0,d2
.endif
1:
 move.l #48640,d1
 move.w d0,d2
 lsr.w #1,d2
 add.l d2,d1
 divu.w d0,d1
 move.w d1,(a1)+
 addq.w #1,d0
 cmp.w #368,d0
 blo 1b
 lea colors(pc),a0
 moveq #0,d7
ramp:
 cmp.w #16,d7
 bne.s 4f
 moveq #1,d6
 moveq #0,d0
1:
 move.w d6,d3
2:
 move.l a0,a2
 moveq #7,d2
3:
 move.l (a2)+,(a1)+
 dbra d2,3b
 subq.w #1,d3
 bne 2b
 move.l a2,a0
 add.w d6,d6
 tst.w d0
 bne.s 3f
 moveq #1,d6
 moveq #1,d0
3:
 cmp.w #16,d6
 blo 1b
 moveq #20,d7
4:
 moveq #0,d6
 move.b (a0)+,d6
 bpl.s expand
 and.w #127,d6
 lsl.w #7,d6
 move.l a1,a2
 suba.w d6,a2
 moveq #31,d1
1:
 move.l (a2)+,(a1)+
 dbra d1,1b
 bra.s nextcolor
expand:
 moveq #0,d5
 moveq #63,d4
1:
 move.l a0,a2
 moveq #2,d3
 moveq #0,d2
2:
 moveq #0,d0
 moveq #0,d1
 move.b 3(a2),d0
 move.b (a2)+,d1
 sub.w d1,d0
 muls.w d5,d0
 mulu.w #63,d1
 add.l d1,d0
 add.l #535,d0
 divu.w #1071,d0
 lsl.w #4,d2
 or.w d0,d2
 dbra d3,2b
 move.w d2,(a1)+
 add.w d6,d5
 cmp.w #63,d5
 bls.s 3f
 sub.w #63,d5
 addq.l #3,a0
3:
 dbra d4,1b
 addq.l #3,a0
nextcolor:
 addq.w #1,d7
 cmp.w #24,d7
 blo ramp
 lea inks,a0
 moveq #5,d0
1:
 clr.w (a0)
 lea 512(a0),a0
 dbra d0,1b
 moveq #0,d0
1:
 moveq #0,d1
2:
 move.w d0,d2
 mulu.w d1,d2
 addq.l #7,d2
 divu.w #15,d2
 move.b d2,(a1)+
 addq.w #1,d1
 cmp.w #16,d1
 blo 2b
 addq.w #1,d0
 cmp.w #16,d0
 blo 1b
 rts
