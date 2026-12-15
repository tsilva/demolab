| Four planes form two axes, with a second ink for the bevel on each axis.
| Widths are half periods. Each Copper line selects two rows and fine scrolls.
.equ strips,radial+FIELD*3
.equ ROW,112
.equ STRIDE,256*ROW
maketiles:
 lea strips,a0
 lea strips+STRIDE,a1
 moveq #1,d7
1:
 move.w d7,d4
 lsr.w #3,d4
 move.w d7,d6
 moveq #0,d5
 moveq #111,d3
2:
 moveq #7,d2
3:
 add.b d0,d0
 or.b d5,d0
 cmp.w d4,d6
 addx.b d1,d1
 subq.w #1,d6
 bne 4f
 move.w d7,d6
 eor.b #1,d5
4:
 dbra d2,3b
 move.b d0,(a0)+
 move.b d1,(a1)+
 dbra d3,2b
 addq.w #1,d7
 cmp.w #257,d7
 blo 1b
 rts
| d0 horizontal coefficient, d1 vertical coefficient, d2 zoom
| return a0 stripe address, d0 period in 10.6 and d1 row step
axis:
 tst.w d0
 bpl 1f
 neg.w d0
 neg.w d1
1:
 cmp.w #12,d0
 bge 2f
 moveq #12,d0
2:
 ext.l d1
 asl.l #6,d1
 divs.w d0,d1
 move.l d2,d3
 divu.w d0,d3
 lea strips,a0
 move.w d3,d0
 subq.w #1,d3
 mulu.w #ROW,d3
 adda.l d3,a0
 lsl.w #7,d0
 rts
tilecopper:
 lea sine(pc),a5
 moveq #0,d7
 move.w local(pc),d7
 move.w d7,d0
 and.w #255,d0
 move.w (a5,d0.w*2),d2
 ext.l d2
 asl.l #3,d2
 add.l #2048,d2
 lsr.w #1,d7
 and.w #255,d7
 move.w (a5,d7.w*2),d1
 add.w #64,d7
 and.w #255,d7
 move.w (a5,d7.w*2),d0
 move.w d0,-(sp)
 move.w d1,-(sp)
 bsr axis
 move.l a0,a1
 move.w d0,d4
 move.w d1,d5
 move.w (sp)+,d0
 move.w (sp)+,d1
 neg.w d1
 bsr axis
 move.l front(pc),a2
 lea PLANE(a2),a2
| Anchor both axes to the centre, then pan in units of texture periods.
 .macro anchor phase,step,period,speed
 move.w local(pc),\phase
 and.l #255,\phase
 mulu.w \period,\phase
 lsr.l #\speed,\phase
 move.w \step,d3
 muls.w #-96,d3
 add.l d3,\phase
 add.l #10432,\phase
 divs.w \period,\phase
 swap \phase
 tst.w \phase
 bpl 1f
 add.w \period,\phase
1:
 .endm
 anchor d6,d5,d4,7
 anchor d7,d1,d0,8
 move.w #0x4c07,d2
tileline:
 cmp.w #7,d2
 bne 1f
 move.l #0xffdffffe,(a2)+
1:
 move.w d2,(a2)+
 move.w #0xfffe,(a2)+
 move.w d6,d3
 lsr.w #8,d3
 lsr.w #2,d3
 add.w d3,d3
 lea (a1,d3.w),a3
 move.w d7,d3
 lsr.w #8,d3
 lsr.w #2,d3
 add.w d3,d3
 lea (a0,d3.w),a4
 .macro tileptr reg,ptr
 move.l \ptr,d3
 move.w #\reg,(a2)+
 swap d3
 move.w d3,(a2)+
 move.w #\reg+2,(a2)+
 swap d3
 move.w d3,(a2)+
 .endm
 tileptr 0xe0,a3
 tileptr 0xe4,a4
 lea STRIDE(a3),a3
 lea STRIDE(a4),a4
 tileptr 0xe8,a3
 tileptr 0xec,a4
 move.w #0x102,(a2)+
 move.w d7,d3
 lsr.w #2,d3
 and.w #0xf0,d3
 move.w d6,a5
 lsr.w #6,d6
 and.w #15,d6
 or.w d6,d3
 eor.w #255,d3
 move.w d3,(a2)+
 move.w a5,d6
 .macro stepcoord c,inc,period
 add.w \inc,\c
 bpl 7f
 add.w \period,\c
 bra 8f
7:
 cmp.w \period,\c
 blo 8f
 sub.w \period,\c
8:
 .endm
 stepcoord d6,d5,d4
 stepcoord d7,d1,d0
 add.w #0x100,d2
 cmp.w #0x0c07,d2
 bne tileline
 move.l #0xfffffffe,(a2)+
 rts
tilecolors:
 move.w #0x4201,0x100(a6)
 move.w #0x0c20,0x106(a6)
 move.l fadeptr(pc),a5
 lea enamel(pc),a0
 lea 0x180(a6),a2
 moveq #15,d7
1:
 move.w (a0)+,d0
 tint
 move.w d0,(a2)+
 dbra d7,1b
 rts
enamel: .word 0x214,0x38b,0x45b,0x103,0x509,0x8fe,0xacf,0x416
 .word 0x636,0x7ef,0x979,0x538,0xef9,0xffe,0xdff,0xd68
