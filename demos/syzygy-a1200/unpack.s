| Decode the four streams into temporary space later used by the conversion
| table. rANS uses a 10-bit slot, with a state in [65536, 16777216).
decode:
 lea packed,a0
 lea lookup,a1
 move.l a1,-(sp)
 bsr rans
 move.l a1,-(sp)
 bsr rans
 move.l a1,-(sp)
 bsr rans
 move.l a1,-(sp)
 bsr rans
 move.l (sp)+,a4
 move.l (sp)+,a3
 move.l (sp)+,a2
 move.l (sp)+,a1
 lea assets,a0
 lea assets+TOTAL,a5
1:
 moveq #0,d0
 move.b (a1)+,d0
 bne 2f
 move.b (a4)+,(a0)+
 bra 4f
2:
 moveq #0,d1
 move.b (a2)+,d1
 lsl.w #8,d1
 move.b (a3)+,d1
 move.l a0,a6
 suba.l d1,a6
 subq.w #1,d0
3:
 move.b (a6)+,(a0)+
 dbra d0,3b
4:
 cmpa.l a5,a0
 blo 1b
 rts
rans:
 move.w (a0)+,d7
 subq.w #1,d7
 move.w (a0)+,d6
 subq.w #1,d6
 lea map,a2
1:
 move.w (a0)+,d0
 move.w (a0)+,d1
 moveq #0,d2
2:
 move.w d0,(a2)+
 move.w d1,(a2)+
 move.l d2,(a2)+
 addq.w #1,d2
 cmp.w d1,d2
 blo 2b
 dbra d6,1b
 lea map,a2
 move.l (a0)+,d0
 moveq #10,d5
3:
 move.w d0,d1
 and.w #1023,d1
 lea (a2,d1.w*8),a3
 move.b 1(a3),(a1)+
 lsr.l d5,d0
 mulu.w 2(a3),d0
 add.l 4(a3),d0
4:
 cmp.l #65536,d0
 bhs 5f
 lsl.l #8,d0
 move.b (a0)+,d0
 bra 4b
5:
 dbra d7,3b
 rts
