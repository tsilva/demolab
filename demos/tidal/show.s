.text
.global start
start:
 movem.l d2-d7/a2-a6,-(sp)
| Check CPU, Denise ID and frame length before taking over a PAL display.
 move.l 4.w,a6
 btst #1,297(a6)
 beq fail
 move.w 0xdff07c,d0
 cmp.b #0xf8,d0
 bne fail
 bsr palcheck
 tst.w d0
 beq fail
 bsr maketiles
 bsr makeradial
 bsr unpack
 bsr mirror
 move.l 4.w,a6
 lea gfxname(pc),a1
 moveq #0,d0
 jsr -552(a6)
 tst.l d0
 beq fail
 move.l d0,a6
 move.l a6,gfx
 move.l 34(a6),view
 suba.l a1,a1
 jsr -222(a6)
 jsr -270(a6)
 jsr -270(a6)
 move.l 4.w,a6
 jsr -132(a6)
 jsr -120(a6)
 lea 0xdff000,a6
 bsr safe
 move.w 0x1c(a6),d0
 or.w #0x8000,d0
 move.w d0,ints
 move.w 0x02(a6),d0
 and.w #0x7ff,d0
 or.w #0x8000,d0
 move.w d0,dma
 move.w 0x10(a6),d0
 or.w #0x8000,d0
 move.w d0,adk
 bsr off
 move.w #0x0200,0x100(a6)
 move.w #0,0x1fc(a6)
 move.w #0x0c00,0x106(a6)
 move.w #0,0x180(a6)
 bsr show
 bsr safe
 bsr off
 move.w #0,0x180(a6)
 move.w #0x0200,0x100(a6)
 move.w #0,0x102(a6)
 move.w #0x0c00,0x106(a6)
 move.l gfx(pc),a5
 move.l 38(a5),0x80(a6)
 move.l 50(a5),0x84(a6)
 move.w #0,0x88(a6)
 move.w adk(pc),0x9e(a6)
 move.w dma(pc),0x96(a6)
 move.w ints(pc),0x9a(a6)
 move.l 4.w,a6
 jsr -126(a6)
 jsr -138(a6)
 move.l gfx(pc),a6
 move.l view(pc),a1
 jsr -222(a6)
 jsr -270(a6)
 jsr -270(a6)
 move.l a6,a1
 move.l 4.w,a6
 jsr -414(a6)
 moveq #0,d0
done:
 movem.l (sp)+,d2-d7/a2-a6
 rts
fail:
 moveq #20,d0
 bra done
off:
 move.w #0x7fff,d0
 move.w d0,0x9a(a6)
 move.w d0,0x96(a6)
 move.w d0,0x9c(a6)
 move.w d0,0x9c(a6)
 move.w d0,0x9e(a6)
 rts
palcheck:
 move.l 0xdff004,d0
 and.l #0x1ff00,d0
 cmp.l #0x10000,d0
 blo palcheck
1:
 move.l 0xdff004,d0
 and.l #0x1ff00,d0
 cmp.l #0x12c00,d0
 bhs 2f
 cmp.l #0x10000,d0
 bhs 1b
 moveq #0,d0
2:
 rts
safe:
 move.l 4(a6),d0
 and.l #0x1ff00,d0
 cmp.l #0x12c00,d0
 bne safe
 rts
gfx: .long 0
view: .long 0
ints: .word 0
dma: .word 0
adk: .word 0
gfxname: .asciz "graphics.library"
.balign 4
.equ PLANE,44*192
.equ LAYER,44*208
.equ IMG,LAYER*5
.equ BUF,PLANE+8192
.equ extra,IMG*7+BUF*2+128+64*288*3+57344+IMG
| Decode the row-delta maps into guarded 352-pixel wide rasters.
unpack:
 lea maps,a0
 lea workspace,a1
 moveq #6,d7
unext:
 move.l a1,a4
 lea IMG(a1),a3
ucomp:
 moveq #0,d0
 move.b (a0)+,d0
 bmi match
1:
 move.b (a0)+,(a1)+
 dbra d0,1b
 bra.s ucheck
match:
 sub.w #126,d0
 moveq #0,d1
 move.w (a0)+,d1
 move.l a1,a2
 suba.l d1,a2
2:
 move.b (a2)+,(a1)+
 dbra d0,2b
ucheck:
 cmpa.l a3,a1
 blo ucomp
 moveq #4,d6
3:
 lea 44(a4),a2
 move.w #207*11-1,d2
4:
 move.l (a4)+,d0
 eor.l d0,(a2)+
 dbra d2,4b
 move.l a2,a4
 dbra d6,3b
 dbra d7,unext
 rts
show:
 move.w #0x4c91,0x8e(a6)
 move.w #0x0cb1,0x90(a6)
 move.w #0x30,0x92(a6)
 move.w #0xd0,0x94(a6)
 move.w #0x200,0x104(a6)
 move.w #0x11,0x10c(a6)
 move.w #2,0x108(a6)
 move.w #2,0x10a(a6)
 move.w #0x8240,0x96(a6)
 lea workspace+IMG*7,a0
 move.l a0,back
 lea BUF(a0),a1
 move.l a1,front
 move.w #32,0x9c(a6)
main:
 move.l back(pc),a0
 move.l front(pc),back
 move.l a0,front
 move.l #0x01000000,0x40(a6)
 move.w #0,0x66(a6)
 move.l a0,0x54(a6)
 move.w #192*64+22,0x58(a6)
 bsr timeline
 cmp.w #9,kind
 bne 4f
 bsr tilecopper
 bra waitvb
4:
 cmp.w #8,kind
 bne normal
 move.l front(pc),a0
 move.l #0xfffffffe,PLANE(a0)
 bra waitvb
normal:
 bsr copper
 bsr dots
waitvb:
 btst #5,0x1f(a6)
 beq waitvb
 move.w #32,0x9c(a6)
 move.w ticks(pc),shown
 move.l front(pc),a0
 lea PLANE(a0),a1
 move.l a1,0x80(a6)
 move.w #0,0x88(a6)
 move.w #0x8380,0x96(a6)
 cmp.w #9,kind
 bne 5f
 bsr tilecolors
 bsr music
 bra checkbutton
5:
 move.w #0x6201,0x100(a6)
 cmp.w #8,kind
 bne 3f
 bsr plasma
 bsr music
 bra checkbutton
3:
 move.w #2,0x108(a6)
 move.w #2,0x10a(a6)
 move.l imageptr(pc),d0
 lea 0xe0(a6),a1
 moveq #4,d7
1:
 move.l d0,(a1)+
 add.l #LAYER,d0
 dbra d7,1b
 move.l a0,(a1)
 bsr music
 bsr palette
checkbutton:
 btst #6,0xbfe001
 beq finished
 addq.w #1,ticks
 cmp.w #9216,ticks
 blo main
finished:
 rts

 .ascii "TIDALX68"
shown: .word 0xffff
ticks: .word 0
local: .word 0
scene: .word 0
kind: .word 0
phase: .word 0
fadeptr: .long 0
colorptr: .long 0
imageptr: .long 0
front: .long 0
back: .long 0
| Map, particle behaviour, secondary palette and scroll style
parts:
 .byte 0,1,0,1, 1,2,0,1, 2,3,0,0, 6,4,0,2
 .byte 4,5,0,3, 3,1,0,1, 5,6,0,0, 6,8,1,3
 .byte 2,3,1,2, 4,7,1,2, 1,9,1,1, 0,1,1,1
timeline:
 moveq #0,d0
 move.w ticks(pc),d0
 divu.w #768,d0
 move.w d0,scene
 lea parts(pc,d0.w*4),a0
 swap d0
 move.w d0,local
 move.w d0,d1
 lsr.w #1,d1
 cmp.w #15,d1
 bls 1f
 move.w #767,d1
 sub.w d0,d1
 lsr.w #1,d1
 cmp.w #15,d1
 bls 1f
 moveq #15,d1
1:
 lsl.w #4,d1
 lea fades(pc,d1.w),a1
 move.l a1,fadeptr
 moveq #0,d1
 move.b (a0)+,d1
 move.w d1,d2
 mulu.w #IMG,d2
 lea workspace,a1
 adda.l d2,a1
 lea 352(a1),a1
 cmp.w #2,d1
 bne 2f
 cmp.w #8,scene
 bne 3f
 lea flipped+352,a1
3:
 move.w ticks(pc),d2
 add.w d2,d2
 and.w #255,d2
 lea sine(pc),a2
 move.w (a2,d2.w*2),d2
 asr.w #4,d2
 muls.w #44,d2
 adda.w d2,a1
2:
 move.l a1,imageptr
 mulu.w #376,d1
 lea colors(pc,d1.w),a1
 move.l a1,colorptr
 moveq #0,d1
 move.b (a0)+,d1
 move.w d1,kind
 move.w (a0),phase
 rts

| Scale one RGB4 ink using the current fade table in a5.
.macro tint
 move.w d0,d1
 move.w d0,d2
 lsr.w #8,d0
 lsr.w #4,d1
 and.w #15,d1
 and.w #15,d2
 move.b (a5,d0.w),d0
 lsl.w #4,d0
 or.b (a5,d1.w),d0
 lsl.w #4,d0
 or.b (a5,d2.w),d0
.endm
palette:
 move.l colorptr(pc),a0
 move.l fadeptr(pc),a5
 move.w #0x0c00,0x106(a6)
 clr.w 0x180(a6)
 lea 0x188(a6),a2
 moveq #11,d7
1:
 move.w (a0)+,d0
 tint
 move.w d0,(a2)+
 dbra d7,1b
 move.w ticks(pc),d0
 lsr.w #1,d0
 tst.b phase
 beq 2f
 neg.w d0
2:
 and.w #15,d0
 lea (a0,d0.w*2),a0
 moveq #15,d7
3:
 move.w (a0)+,d0
 tint
 move.w d0,(a2)+
 dbra d7,3b
 move.w #0x2c00,0x106(a6)
 lea 0x180(a6),a2
 move.w #0xaff,d0
 tst.b phase
 beq 4f
 move.w #0xfab,d0
4:
 move.w ticks(pc),d1
 and.l #65535,d1
 divu.w #24,d1
 swap d1
 cmp.w #4,d1
 bhi 6f
 move.w #0xfff,d0
6:
 tint
 moveq #31,d7
5:
 move.w d0,(a2)+
 dbra d7,5b
 move.w #0x0c00,0x106(a6)
 rts
copper:
 move.l front(pc),a0
 lea PLANE(a0),a0
 move.l colorptr(pc),a1
 lea 88(a1),a1
 move.l fadeptr(pc),a5
 lea sine(pc),a3
 move.w #0x4c07,d6
 moveq #47,d7
 move.w ticks(pc),d5
 add.w d5,d5
 move.w phase(pc),d4
 and.w #255,d4
1:
 cmp.w #0x0007,d6
 bne 2f
 move.l #0xffdffffe,(a0)+
2:
 move.w d6,(a0)+
 move.w #0xfffe,(a0)+
 move.w #0x102,(a0)+
 moveq #0,d0
 tst.w d4
 beq 6f
 cmp.w #1,d4
 bne 3f
 cmp.w #14,d7
 bhi 6f
 cmp.w #8,d7
 bhi 9f
 cmp.w #3,d7
 bhi 6f
9:
 add.w #33,d5
3:
 and.w #255,d5
 move.w (a3,d5.w*2),d0
 cmp.w #3,d4
 bne 4f
 addq.w #6,d5
4:
 asr.w #4,d0
6:
 addq.w #8,d0
 move.w d0,d1
 lsl.w #4,d0
 or.w d1,d0
 move.w d0,(a0)+
 add.w #0x400,d6
 addq.w #2,d5
 .irp reg,0x182,0x184,0x186
 move.w #\reg,(a0)+
 move.w (a1)+,d0
 tint
 tst.b phase
 beq 8f
 move.w d0,d1
 and.w #0x0f0,d0
 move.w d1,d2
 lsr.w #8,d1
 lsl.w #8,d2
 and.w #0xf00,d2
 or.w d1,d0
 or.w d2,d0
8:
 move.w d0,(a0)+
 .endr
 dbra d7,1b
 move.l #0xfffffffe,(a0)+
 rts
.equ flipped,strips+STRIDE*2
mirror:
 lea workspace+IMG*2,a0
 lea flipped,a1
 lea reversebits(pc),a2
 move.w #208*5-1,d7
 moveq #0,d0
1:
 lea 44(a1),a1
 moveq #43,d6
2:
 move.b (a0)+,d0
 move.b (a2,d0.w),-(a1)
 dbra d6,2b
 lea 44(a1),a1
 dbra d7,1b
 rts
reversebits: .incbin "reverse.bin"
.include "player.s"
.include "dots.s"
.include "plasma.s"
.include "tiles.s"
.balign 4
fades: .incbin "fade.bin"
sine: .incbin "sine.bin"
colors: .incbin "colors.bin"
score: .incbin "score.bin"
samples: .incbin "samples.bin"
maps: .incbin "maps.bin"
.balign 4
workspace:
