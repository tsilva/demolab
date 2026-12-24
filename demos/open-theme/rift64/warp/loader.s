.text
 | The compressed prefix and patch list stay below the destination.
 | Copy the remaining asset bytes backwards before expanding the prefix.
 movem.l a2-a4,-(sp)
 lea payload(pc),a0
 | The image fields follow the program at offset 4 mod 8.
 | Both those fields and the BSS particle trails need 8-byte alignment.
 move.l target(pc),d0
 bset #2,d0
 move.l d0,a2
 move.l a2,a1
 lea tail(pc),a3
 lea PREFIX+3328(a2),a4
 adda.l #REST,a3
 adda.l #REST,a4
 move.w #REST/4-1,d0
1:
 move.l -(a3),-(a4)
 dbra d0,1b
 movem.l d2-d7/a5,-(sp)
 lea PREFIX(a2),a5
 lea 81920(a2),a3
 move.l a3,a4
 move.w #317,d3
 bsr expand
 move.w #13,d3
 bsr expand
 move.l (a0)+,d6
next:
 move.l d6,d1
 and.w #2047,d1
 move.l (a4,d1.w*4),d1
 moveq #11,d2
 bsr read
 cmp.w #256,d1
 bhs.s match
 move.b d1,(a1)+
 bra.s done
match:
 move.w d1,d5
 sub.w #255,d5
 moveq #0,d1
 move.b d6,d1
 move.l 8192(a4,d1.w*4),d1
 moveq #8,d2
 bsr read
 moveq #1,d0
 lsl.l d1,d0
 move.l d0,d4
 subq.l #1,d0
 and.l d6,d0
 add.l d4,d0
 lsr.l d1,d6
 bsr norm
 move.l a1,a3
 suba.w d0,a3
1:
 move.b (a3)+,(a1)+
 dbra d5,1b
done:
 cmpa.l a5,a1
 blo.s next
 move.l a4,a3
 | Seven transition distributions for the percussion gain indices.
 moveq #6,d5
1:
 moveq #7,d3
 bsr expand
 dbra d5,1b
 move.l (a0)+,d6
 move.w #3327,d5
 moveq #4,d4
1:
 subq.w #1,d4
 lsl.w #8,d4
 move.b d6,d4
 move.l (a4,d4.w*4),d1
 moveq #8,d2
 bsr read
 move.w d1,d4
 lsl.w #5,d1
 move.l d6,d0
 and.w #31,d0
 or.b d0,d1
 move.b d1,(a1)+
 lsr.l #5,d6
 bsr norm
 dbra d5,1b
 movem.l (sp)+,d2-d7/a5
 bra.s relocate
expand:
 moveq #0,d1
1:
 moveq #0,d0
 move.b (a0)+,d0
 beq.s 3f
 move.w d0,d2
 lsl.w #8,d2
 swap d2
 move.w d1,d2
 subq.w #1,d0
2:
 move.l d2,(a3)+
 add.l #65536,d2
 dbra d0,2b
3:
 addq.w #1,d1
 dbra d3,1b
 rts
read:
 lsr.l d2,d6
 move.l d1,d0
 swap d0
 moveq #0,d2
 move.b d0,d2
 lsr.w #8,d0
 mulu.w d0,d6
 add.l d2,d6
norm:
 cmp.l #65536,d6
 bhs.s 2f
 lsl.l #8,d6
 move.b (a0)+,d6
 bra.s norm
2:
 rts
relocate:
 move.l a2,d1
 bsr.s patch
 move.l workspace(pc),d1
 addq.l #7,d1
 and.l #-8,d1
 bsr.s patch
 move.l a6,-(sp)
 move.l 4.w,a6
 jsr -636(a6)
 move.l (sp)+,a6
 move.l a2,a0
 movem.l (sp)+,a2-a4
 jmp (a0)
patch:
 moveq #0,d0
1:
 move.w (a0)+,d0
 beq.s 2f
 add.l d1,(a2,d0.l)
 bra.s 1b
2:
 rts
target: .long 16384
workspace: .long 0
payload: .incbin "stream.bin"
.balign 4
tail:
