.text
 | The compressed prefix and patch list stay below the destination.
 | Copy the remaining asset bytes backwards before expanding the prefix.
 movem.l a2-a4,-(sp)
 lea payload(pc),a0
.ifdef TURBO
 | The image fields follow the program at offset 4 mod 8.
 | Both those fields and the BSS particle trails need 8-byte alignment.
 move.l target(pc),d0
 bset #2,d0
 move.l d0,a2
.else
 move.l target(pc),a2
.endif
 move.l a2,a1
 lea tail(pc),a3
 lea PREFIX(a2),a4
 adda.l #REST,a3
 adda.l #REST,a4
 move.w #REST/4-1,d0
1:
 move.l -(a3),-(a4)
 dbra d0,1b
next:
 moveq #0,d0
 move.b (a0)+,d0
 bmi.s match
 beq.s relocate
 subq.w #1,d0
1:
 move.b (a0)+,(a1)+
 dbra d0,1b
 bra.s next
match:
 lsl.w #8,d0
 move.b (a0)+,d0
 move.w d0,d1
 and.w #4095,d1
 move.l a1,a3
 suba.w d1,a3
 rol.w #4,d0
 and.w #7,d0
 addq.w #2,d0
1:
 move.b (a3)+,(a1)+
 dbra d0,1b
 bra.s next
relocate:
 move.l a2,d1
 bsr.s patch
 move.l workspace(pc),d1
.ifdef TURBO
 addq.l #7,d1
 and.l #-8,d1
.endif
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
