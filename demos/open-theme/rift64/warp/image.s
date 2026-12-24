| Three paintings share a byte rANS stream. Each 549-byte record holds
| the destination rectangle, palette, context map and eight distributions.
| Predict from adjacent indices and decode the signed residual. Preserve
| the stream state across jobs so only the opening is needed at startup.
paintings:
 lea paintmem+4096,a0
 move.w #-255,d0
1:
 move.w d0,d1
 cmp.w #-2,d1
 bge.s 2f
 moveq #-2,d1
2:
 cmp.w #2,d1
 ble.s 3f
 moveq #2,d1
3:
 move.w d1,(a0,d0.w*2)
 muls.w #5,d1
 move.w d1,1024(a0,d0.w*2)
 muls.w #5,d1
 move.w d1,2048(a0,d0.w*2)
 addq.w #1,d0
 cmp.w #256,d0
 blt.s 1b
 lea pics,a4
 lea imagebits,a0
 move.l (a0)+,d6
 lea scratch,a5
 bsr paint
 movem.l d6-d7/a0/a4,painting
 rts
painting: .space 16
paint:
 lea paintmem,a1
 lea 262(a4),a2
 moveq #62,d0
1:
 moveq #0,d1
 move.b (a2)+,d1
 ror.w #8,d1
 move.w d1,(a1)+
 dbra d0,1b
 lea paintmem,a1
 lea 262+63(a4),a2
 lea fields+4*IMG+24000,a3
 moveq #7,d7
4:
 moveq #0,d3
3:
 moveq #0,d1
 move.w (a2)+,d1
 beq.s 5f
 moveq #0,d2
 move.w d3,d0
 neg.w d0
 asr.w #1,d0
 btst #0,d3
 bne.s 1f
 neg.w d0
1:
 move.w d2,-(sp)
 move.w d2,d2
 move.l d1,d5
 swap d5
 move.b d0,d5
2:
 move.l d5,(a3)+
 add.l #256,d5
 addq.w #1,d2
 cmp.w d1,d2
 blo.s 2b
 addq.l #2,sp
 bsr pollgfx
5:
 addq.w #1,d3
 cmp.w #14,d3
 blo.s 3b
 dbra d7,4b
 clr.b 8191(a1)
 lea paintmem+8192,a2
 moveq #0,d0
 move.w #287,d1
1:
 move.l d0,(a2)+
 dbra d1,1b
 lea -768(a2),a2
 adda.w (a4),a5
 move.w 4(a4),d5
 lea 6(a4),a3
 lea fields+4*IMG+24000,a6
yline:
 move.w 2(a4),d4
xline:
 moveq #0,d0
 move.b -1(a2),d0
 moveq #0,d1
 move.b -384(a2),d1
 moveq #0,d2
 move.b -385(a2),d2
 sub.w d2,d0
 sub.w d2,d1
 moveq #0,d3
 move.b -383(a2),d3
 sub.w d1,d3
 sub.w d2,d3
 move.w 6144(a1,d0.w*2),d0
 add.w 5120(a1,d1.w*2),d0
 add.w 4096(a1,d3.w*2),d0
 move.w d0,d7
 bpl.s 1f
 neg.w d0
1:
 move.w (a1,d0.w*2),d1
 move.l d6,d0
 and.w #255,d0
 or.w d1,d0
 move.l (a6,d0.w*4),d2
 moveq #8,d1
 lsr.l d1,d6
 move.w d2,d3
 swap d2
 mulu.w d2,d6
 lsr.w #8,d3
 add.l d3,d6
 cmp.l #65536,d6
 bhs.s 2f
1:
 lsl.l #8,d6
 move.b (a0)+,d6
 cmp.l #65536,d6
 blo.s 1b
2:
 swap d2
 move.b d2,d0
 cmp.b #-7,d0
 bne.s 1f
 move.b d6,d0
 lsr.l #8,d6
 cmp.l #65536,d6
 bhs.s 2f
 lsl.l #8,d6
 move.b (a0)+,d6
2:
 lsr.b #1,d0
 bcc.s 1f
 not.b d0
1:
 tst.w d7
 bpl.s 1f
 neg.b d0
1:
 moveq #0,d1
 move.b -1(a2),d1
 moveq #0,d2
 move.b -384(a2),d2
 cmp.w d1,d2
 bhs.s 2f
 exg d1,d2
2:
 moveq #0,d3
 move.b -385(a2),d3
 cmp.w d2,d3
 bhs.s 3f
 cmp.w d1,d3
 bls.s 4f
 add.w d2,d1
 sub.w d3,d1
 bra.s 3f
4:
 move.w d2,d1
3:
 add.b d0,d1
 move.b d1,(a2)+
 move.b (a3,d1.w),(a5)+
 move.w d4,d0
 and.w #15,d0
 bne.s 1f
 bsr pollgfx
1:
 subq.w #1,d4
 bne xline
 move.w #384,d0
 sub.w 2(a4),d0
 adda.w d0,a5
 adda.w d0,a2
 cmpa.l #paintmem+8192+3*384,a2
 blo.s 1f
 lea -384(a2),a2
 lea -768(a2),a6
 moveq #95,d0
2:
 move.l (a2)+,(a6)+
 dbra d0,2b
 move.l a6,a2
 lea fields+4*IMG+24000,a6
1:
 subq.w #1,d5
 bne yline
 lea 549(a4),a4
 rts
