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
 bsr init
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
 move.w #0x2100,0x1e4(a6)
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
.equ PLANE,4096
.equ BUF,PLANE*6
.include "offsets.inc"
.equ song,assets+TOTAL
.equ lookup,song+8192
.equ map,lookup+131072
.equ neontex,map+160*88*2
.equ templetex,neontex+65536
.equ chunky,templetex+65536
.equ buffer1,chunky+8192
.equ buffer2,buffer1+BUF
.equ streettex,buffer2+BUF
.equ cached,streettex+65536
.equ extra,cached+BUF*2-assets+64
| LZ backreferences can overlap. The unpacked tables live after the code hunk.
unpack:
 move.l a1,a3
 adda.l d7,a3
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
 rts
.include "unpack.s"
init:
 bsr decode
 lea packedmusic,a0
 lea song,a1
 move.l #8192,d7
 bsr unpack
 bsr project
| Pairs of six-bit pixels expand to six four-bit plane fragments.
 lea lookup,a0
 moveq #0,d7
1:
 moveq #0,d6
2:
 move.w d7,d4
 move.w d6,d5
 moveq #5,d3
3:
 moveq #0,d0
 lsr.w #1,d4
 bcc 4f
 moveq #12,d0
4:
 lsr.w #1,d5
 bcc 5f
 or.w #3,d0
5:
 move.b d0,(a0)+
 dbra d3,3b
 addq.w #2,a0
 addq.w #1,d6
 cmp.w #64,d6
 blo 2b
 lea 1536(a0),a0
 addq.w #1,d7
 cmp.w #64,d7
 blo 1b
 rts
show:
 move.w #0x6ca1,0x8e(a6)
 move.w #0xeca1,0x90(a6)
 move.w #0x2000,0x1e4(a6)
 move.w #0x48,0x92(a6)
 move.w #0xc0,0x94(a6)
 move.w #0,0x102(a6)
 move.w #0x200,0x104(a6)
 move.w #0x11,0x10c(a6)
 clr.w 0x108(a6)
 clr.w 0x10a(a6)
 move.w #0x8240,0x96(a6)
 lea buffer1,a0
 move.l a0,front
 lea buffer2,a0
 move.l a0,back
 move.w #1,stopflag
 lea cached,a0
 move.l a0,back
 lea starlight,a0
 lea chunky,a2
 bsr copy
 bsr convert
 lea cached+BUF,a0
 move.l a0,back
 lea nebula,a0
 lea chunky,a2
 bsr copy
 bsr convert
 lea buffer2,a0
 move.l a0,back
 clr.w stopflag
 move.w #32,0x9c(a6)
| Draw into the hidden bank. VBlank service keeps audio on its own timebase.
main:
 bsr schedule
 bsr draw
 move.w #1,ready
1:
 bsr poll
 tst.w stopflag
 bne 2f
 tst.w ready
 bne 1b
 bra main
2:
 rts
poll:
 btst #5,0x1f(a6)
 bne.s vb
 rts
vb:
 move.w #32,0x9c(a6)
 tst.w stopflag
 bne vret
 move.w ticks(pc),shown
 movem.l d0-d7/a0-a5,-(sp)
 tst.w ready
 beq 1f
 move.l front(pc),d0
 move.l back(pc),front
 move.l d0,back
 move.w drawn(pc),visible
 move.w pindex(pc),current
 clr.w ready
 move.w #0x6201,0x100(a6)
 move.w #0x8300,0x96(a6)
1:
 move.l front(pc),d0
 cmp.w #1,current
 bne 5f
 move.l #cached,d0
5:
 cmp.w #4,current
 bne 6f
 move.l #cached+BUF,d0
6:
 lea 0xe0(a6),a0
 moveq #3,d1
2:
 move.l d0,(a0)+
 add.l #PLANE,d0
 dbra d1,2b
 move.l front(pc),d0
 add.l #4*PLANE,d0
 move.l d0,(a0)+
 add.l #PLANE,d0
 move.l d0,(a0)
 bsr music
 bsr palette
 addq.w #1,ticks
 btst #6,0xbfe001
 beq 3f
 cmp.w #6000,ticks
 blo 4f
3:
 move.w #1,stopflag
4:
 movem.l (sp)+,d0-d7/a0-a5
vret:
 rts
.ascii "SYZYGY68"
shown: .word 0xffff
ticks: .word 0
visible: .word 0xffff
drawn: .word 0
local: .word 0
kind: .word 0
current: .word 0
pindex: .word 0
ready: .word 0
stopflag: .word 0
front: .long 0
back: .long 0
schedule:
 moveq #0,d0
 move.w ticks(pc),d0
 move.w d0,drawn
 divu.w #750,d0
 move.w d0,d1
 swap d0
 cmp.w #6,d1
 bne 2f
 cmp.w #375,d0
 blo 2f
 cmp.w #563,d0
 bhs 2f
 sub.w #375,d0
 mulu.w #32,d0
 divu.w #750,d0
 lea montage(pc),a0
 moveq #0,d1
 move.b (a0,d0.w),d1
 move.l d0,d2
 swap d2
 and.l #65535,d2
 mulu.w #3,d2
 lsr.w #6,d2
 mulu.w #70,d0
 add.w d2,d0
2:
 move.w d0,local
 move.w d1,kind
 cmp.w #375,d0
 blo 4f
 cmp.w #3,d1
 bne 3f
 moveq #8,d1
3:
 cmp.w #6,d1
 bne 4f
 moveq #9,d1
4:
 move.w d1,pindex
 rts
montage: .byte 2,3,1,5,2,4,3,1
palette:
 move.w current(pc),d0
 lsl.w #7,d0
 lea palettes(pc,d0.w),a0
 moveq #0,d0
 move.w ticks(pc),d0
 divu.w #750,d0
 move.w d0,d1
 swap d0
 moveq #15,d2
 tst.w d1
 bne 1f
 cmp.w #120,d0
 bhs 5f
 lsr.w #3,d0
 move.w d0,d2
 bra 5f
1:
 cmp.w #7,d1
 bne 2f
 cmp.w #630,d0
 blo 2f
 move.w #750,d2
 sub.w d0,d2
 lsr.w #3,d2
 bra 5f
2:
 cmp.w #11,d0
 bhs 4f
 moveq #26,d2
 sub.w d0,d2
4:
 cmp.w #746,d0
 blo 5f
 move.w d0,d2
 sub.w #730,d2
5:
 lsl.w #4,d2
 lea fades(pc,d2.w),a5
 move.l a5,a4
 cmp.w #7,current
 bne 8f
 move.w ticks(pc),d0
 cmp.w #5570,d0
 blo 8f
 sub.w #5570,d0
 lsr.w #4,d0
 cmp.w #15,d0
 blo 9f
 moveq #15,d0
9:
 neg.w d0
 add.w #15,d0
 lsl.w #4,d0
 lea fades(pc,d0.w),a5
8:
| Write both halves of each AGA palette entry at normal exposure.
| Scene transitions use the smaller RGB4 interpolation table instead.
 cmp.w #240,d2
 bne scaled
 cmpa.l a4,a5
 bne scaled
 .irp bank,0x0c20,0x2c20
 move.w #\bank,0x106(a6)
 lea 0x180(a6),a2
 .rept 16
 move.l (a0)+,(a2)+
 .endr
 .endr
 lea 1152(a0),a0
 .irp bank,0x0e20,0x2e20
 move.w #\bank,0x106(a6)
 lea 0x180(a6),a2
 .rept 16
 move.l (a0)+,(a2)+
 .endr
 .endr
 move.w #0x0c20,0x106(a6)
 rts
scaled:
 move.w #0x0c20,d3
 moveq #1,d6
6:
 move.w d3,0x106(a6)
 lea 0x180(a6),a2
 moveq #31,d7
7:
 tst.w d6
 bne 1f
 tst.w d7
 bne 1f
 move.l a4,a5
1:
 move.w (a0)+,d0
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
 move.w d0,(a2)+
 dbra d7,7b
 add.w #0x2000,d3
 dbra d6,6b
 move.w #0x0c20,0x106(a6)
 rts
.include "music.s"
.include "display.s"
.balign 4
palettes: .incbin "pal.bin"
sine: .incbin "sine.bin"
fades: .incbin "fade.bin"
instruments: .incbin "instruments.bin"
packedmusic: .incbin "song.bin"
packed: .incbin "assets.bin"
.balign 4
assets:
