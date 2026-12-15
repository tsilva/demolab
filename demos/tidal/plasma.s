| Interference. Two independent 3-bit radial maps share a single source.
| The 68020 builds the field once from squared distances, with no division.
.equ FIELD,64*288
.equ radial,workspace+IMG*7+BUF*2
makeradial:
 lea radial,a0
 lea FIELD(a0),a1
 lea FIELD(a1),a2
 move.w #-144,d7
1:
 move.w d7,d6
 muls.w d7,d6
 move.w #-256,d5
2:
 moveq #7,d4
3:
 move.w d5,d3
 muls.w d5,d3
 add.w d6,d3
 lsl.w #3,d3
 addx.b d0,d0
 add.w d3,d3
 addx.b d1,d1
 add.w d3,d3
 addx.b d2,d2
 addq.w #1,d5
 dbra d4,3b
 move.b d2,(a0)+
 move.b d1,(a1)+
 move.b d0,(a2)+
 cmp.w #256,d5
 bne 2b
 addq.w #1,d7
 cmp.w #144,d7
 bne 1b
 rts
plasma:
 move.w #22,0x108(a6)
 move.w #22,0x10a(a6)
 lea sine(pc),a1
 move.w local(pc),d7
 move.w d7,d0
 move.w d7,d1
 add.w d1,d1
 lea 0xe0(a6),a3
 bsr fieldxy
 move.w d2,d6
 move.w d7,d0
 lsr.w #1,d0
 add.w #72,d0
 move.w d7,d1
 neg.w d1
 add.w #30,d1
 lea 0xe4(a6),a3
 bsr fieldxy
 lsl.w #4,d2
 or.w d6,d2
 move.w d2,0x102(a6)
 move.l fadeptr(pc),a5
 lea interference(pc),a0
 move.w #0x0c20,d3
 moveq #1,d6
1:
 move.w d3,0x106(a6)
 lea 0x180(a6),a2
 moveq #31,d7
2:
 move.w (a0)+,d0
 tint
 move.w d0,(a2)+
 dbra d7,2b
 add.w #0x2000,d3
 dbra d6,1b
 move.w #0x0c20,0x106(a6)
 rts
fieldxy:
 and.w #255,d0
 and.w #255,d1
 move.w (a1,d0.w*2),d0
 move.w (a1,d1.w*2),d1
 asr.w #1,d0
 add.w #80,d0
 asr.w #2,d1
 add.w #48,d1
 lsl.w #6,d1
 move.w d0,d2
 and.w #15,d2
 lsr.w #4,d0
 add.w d0,d0
 add.w d0,d1
 lea radial,a4
 adda.w d1,a4
 move.l a4,(a3)
 lea FIELD(a4),a4
 move.l a4,8(a3)
 lea FIELD(a4),a4
 move.l a4,16(a3)
 rts
interference: .incbin "interference.bin"
