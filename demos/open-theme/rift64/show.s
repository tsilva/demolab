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
.ifndef FAST
 bsr init
.ifdef COMPACT
 bsr decode_music
 bsr detail
 bsr smalltables
.endif
.endif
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
.ifdef FAST
 | AGA 32-bit fetches leave memory cycles for the audio decoder.
 move.w #1,0x1fc(a6)
.else
 move.w #0,0x1fc(a6)
.endif
 move.w #0x0c00,0x106(a6)
 move.w #0,0x180(a6)
.ifdef FAST
 .ifdef WARP
 lea scratch,a0
 move.w #IMG/4-1,d0
1:
 clr.l (a0)+
 dbra d0,1b
 .endif
 bsr init
 .ifdef WARP
 bsr warm
 bsr tables
 .endif
 bsr decode_music
 lea 0xdff000,a6
 bsr smalltables
 lea 0xdff000,a6
.endif
 bsr show
 bsr safe
 .ifndef SILENT
 clr.w 0xa8(a6)
 clr.w 0xb8(a6)
 .endif
 bsr off
.ifdef FAST
 clr.w 0x1fc(a6)
.endif
 move.w #0x0011,0x10c(a6)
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
.equ PLANE,48*208
| Warp can erase the next trail while projecting into the current one.
.ifdef WARP
.equ TRAILS,6
.equ TABLEPAD,PLANE
.equ ROOTSPACE,8256
.else
.equ TRAILS,5
.equ TABLEPAD,0
.equ ROOTSPACE,0
.endif
.equ IMG,PLANE*8
.equ ring,fields+6*IMG
.ifdef COMPACT
.equ scratch,ring
.equ lists,scratch
.ifdef FAST
.ifdef TURBO
.equ trail,pcm+342784
.equ extra,12*IMG+2048+64+140288+TABLEPAD+ROOTSPACE
.else
.equ trail,pcm+342016
.equ extra,12*IMG+2048+64+124928
.endif
.else
.equ trail,lists+8192
.equ extra,12*IMG+2048+64
.endif
.include "compact/compact.s"
.include "compact/transpose.s"
.ifdef FAST
.include "fast/mdct.s"
.else
.include "compact/mdct.s"
.endif
.include "compact/smalltables.s"
.include "compact/detail.s"
.else
.equ scratch,ring+65536
.equ lists,scratch
.equ trail,lists+8192
.equ extra,6*IMG+65536+IMG+64
.include "unpack.s"
.include "player.s"
.endif

show:
 move.w #0x4e91,0x8e(a6)
 move.w #0xfeb1,0x90(a6)
 move.w #0x2000,0x1e4(a6)
 move.w #0x30,0x92(a6)
.ifdef FAST
 move.w #0xc0,0x94(a6)
.else
 move.w #0xc8,0x94(a6)
.endif
 move.w #0x200,0x104(a6)
 move.w #0x11,0x10c(a6)
 move.w #0x8240,0x96(a6)
 lea lists,a0
 move.l a0,front
 lea 4096(a0),a0
 move.l a0,back
.ifdef FAST
 bsr pattern
 move.l front(pc),a0
 bsr pattern
.ifdef TURBO
 lea trail,a0
 move.w #TRAILS*PLANE/4-1,d0
.else
 lea pcm+336128,a0
 move.w #(TRAILS*PLANE+5888)/4-1,d0
.endif
.else
 lea trail,a0
 move.w #TRAILS*PLANE/4-1,d0
.endif
1:
 clr.l (a0)+
 dbra d0,1b
 .ifndef SILENT
.ifdef TURBO
 | Duplicate each palette ramp for contiguous reads across a wrap.
 lea inks,a0
 lea pcm+336640,a1
 moveq #23,d0
1:
 moveq #31,d1
2:
 move.l (a0)+,128(a1)
 move.l -4(a0),(a1)+
 dbra d1,2b
 lea 128(a1),a1
 dbra d0,1b
.endif
 bsr prefill
 .endif
 move.w #32,0x9c(a6)
.ifdef FAST
 | Reuse the invariant words in both Copper lists. The particle scene
 | overwrites their headers, so restore each once when it ends.
 bra.s main
pattern:
 move.l #0x4e07fffe,d0
1:
 move.l d0,(a0)+
 move.l #0x01020000,(a0)+
 move.l #0x01080008,(a0)+
 move.l #0x010a0008,(a0)+
 add.l #0x1000000,d0
 cmp.l #0xfe07fffe,d0
 blo 1b
 rts
.endif
main:
 bsr schedule
.ifdef FAST
 cmp.w #1602,ticks
 beq.s 6f
 cmp.w #1603,ticks
 bne.s 7f
6:
 move.l back(pc),a0
 bsr pattern
7:
.endif
 bsr raster
 bsr sparks
 cmp.w #4,kind
 bne 1f
.ifdef WARP
 bsr erase
.endif
 bsr particles
1:
 .ifndef SILENT
 bsr audio
 .endif
.ifdef FAST
 bsr refill
 lea 0xdff000,a6
.endif
vb:
 btst #5,0x1f(a6)
 beq vb
 move.w #32,0x9c(a6)
 move.w ticks(pc),shown
 move.l back(pc),a0
 move.l front(pc),back
 move.l a0,front
 move.l a0,0x80(a6)
 move.w #0,0x88(a6)
.ifdef TURBO
 | Switch to 64-bit fetches only on scenes without multiplexed sprites.
 cmp.w #3,kind
 blo.s 1f
 move.w #3,0x1fc(a6)
 move.w #0x18,0x92(a6)
 move.w #0xb8,0x94(a6)
 bra.s 2f
1:
 move.w #1,0x1fc(a6)
 move.w #0x30,0x92(a6)
 move.w #0xc0,0x94(a6)
2:
.endif
 move.w #0x0211,0x100(a6)
 move.w #0x8380,0x96(a6)
 cmp.w #2,kind
 bhi 8f
 lea 3072(a0),a1
 lea 0x120(a6),a2
 moveq #7,d0
1:
 move.l a1,(a2)+
 lea 100(a1),a1
 dbra d0,1b
 move.w #0x0224,0x104(a6)
 move.w #0x0077,0x10c(a6)
 move.w #0x8020,0x96(a6)
 bra 9f
8:
 move.w #32,0x96(a6)
9:
 .ifndef SILENT
 cmp.w #2100,ticks
 blo 7f
 clr.w 0xa8(a6)
 clr.w 0xb8(a6)
7:
 move.w #0x8203,0x96(a6)
 .endif
 move.l imageptr(pc),d0
 lea 0xe0(a6),a0
 .rept 4
 move.l d0,(a0)+
 add.l #PLANE,d0
 .endr
 cmp.w #4,kind
 bne 2f
 move.l tailptr(pc),d0
.ifdef TURBO
 lea trail+TRAILS*PLANE+16*48,a1
.else
 lea trail+TRAILS*PLANE+16*48+4,a1
.endif
 moveq #3,d7
1:
 move.l d0,(a0)+
 add.l #PLANE,d0
 cmpa.l d0,a1
 bne 3f
 sub.l #TRAILS*PLANE,d0
3:
 dbra d7,1b
 bra 4f
2:
 .rept 4
 move.l d0,(a0)+
 add.l #PLANE,d0
 .endr
4:
 cmp.w #4,kind
 bne 5f
 cmp.w #240,fade
 bne 5f
 cmp.w #15,local
 bhi 6f
5:
 bsr palette
6:
 btst #6,0xbfe001
 beq finished
 addq.w #1,ticks
 cmp.w #2150,ticks
 blo main
finished:
.ifdef WARP
 bsr waitblit
.endif
 rts
.ascii "RIFT2026"
shown: .word 0xffff
ticks: .word 0
kind: .word 0
local: .word 0
front: .long 0
back: .long 0
imageptr: .long 0
tailptr: .long 0
fade: .word 0
phases: .space 8
| End tick, field, rates for each material (in eighths of a palette stop).
cuts:
 .word 320,0
 .byte 0,0,0,-6
 .word 642,1
 .byte 0,0,-9,12
 .word 962,2
 .byte 0,-12,-12,-12
 .word 1282,3
 .byte 0,1,-1,2
 .word 1602,4
 .byte 0,0,0,0
 .word 1842,5
 .byte 0,-6,5,-8
 .word 1862,3
 .byte 0,-4,4,0
 .word 1882,2
 .byte 0,-22,-22,-22
 .word 1902,5
 .byte 0,-14,12,-16
 .word 1946,1
 .byte 0,0,-16,16
 .word 2150,0
 .byte 0,0,0,5
schedule:
 lea cuts(pc),a0
 move.w ticks(pc),d0
 moveq #0,d1
1:
 cmp.w (a0),d0
 blo 2f
 move.w (a0),d1
 addq.l #8,a0
 bra 1b
2:
 sub.w d1,d0
 move.w d0,local
 move.w 2(a0),kind
 move.w (a0),d2
 sub.w ticks(pc),d2
 moveq #15,d3
 cmp.w #1842,d1
 blo 8f
 cmp.w #1946,d1
 blo 6f
8:
 tst.w d1
 bne 3f
 lsr.w #2,d0
3:
 cmp.w #2150,(a0)
 bne 4f
 lsr.w #2,d2
4:
 cmp.w #1946,d1
 bhs 9f
 cmp.w #642,d1
 blo 9f
 lsl.w #2,d0
 lsl.w #2,d2
9:
 cmp.w d3,d0
 bhs 5f
 move.w d0,d3
5:
 cmp.w d3,d2
 bhs 6f
 move.w d2,d3
6:
 lsl.w #4,d3
 move.w d3,fade
 addq.l #4,a0
 lea phases(pc),a1
 moveq #3,d7
7:
 move.b (a0)+,d1
 ext.w d1
 muls.w local(pc),d1
 asr.w #3,d1
 and.w #63,d1
 add.w d1,d1
 move.w d1,(a1)+
 dbra d7,7b
 rts
| Bank 0 is black outside the display. Each pair of banks shares a track.
palette:
.ifdef TURBO
 cmp.w #240,fade
 bne faded
 lea pcm+336640,a0
 move.w kind(pc),d0
 lsl.w #8,d0
 lea (a0,d0.w*4),a0
 lea phases(pc),a1
 move.w #0x0c00,d6
 moveq #3,d7
1:
 move.w (a1)+,d5
 lea (a0,d5.w),a3
 moveq #1,d4
2:
 move.w d6,0x106(a6)
 add.w #0x2000,d6
 lea 0x180(a6),a2
 .rept 32
 move.w (a3)+,(a2)+
 .endr
 dbra d4,2b
 lea 256(a0),a0
 dbra d7,1b
 move.w #0x0c00,0x106(a6)
 rts
faded:
.endif
 move.w kind(pc),d0
 lsl.w #8,d0
 add.w d0,d0
.ifdef COMPACT
 lea inks,a0
 adda.w d0,a0
 lea phases(pc),a1
 lea fades,a5
.else
 lea inks(pc,d0.w),a0
 lea phases(pc),a1
 lea fades(pc),a5
.endif
 adda.w fade(pc),a5
 move.w #0x0c00,d6
 moveq #3,d7
1:
 move.w (a1)+,d5
 moveq #1,d4
2:
 move.w d6,0x106(a6)
 add.w #0x2000,d6
 lea 0x180(a6),a2
.ifndef TURBO
 cmp.w #240,fade
 bne 6f
 moveq #31,d3
4:
 move.w (a0,d5.w),(a2)+
 addq.w #2,d5
 and.w #126,d5
 dbra d3,4b
 bra 5f
.endif
6:
 moveq #31,d3
3:
 move.w (a0,d5.w),d0
 addq.w #2,d5
 and.w #126,d5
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
 dbra d3,3b
5:
 dbra d4,2b
 lea 128(a0),a0
 dbra d7,1b
 move.w #0x0c00,0x106(a6)
 rts
.ifdef WARP
.include "warp/sparks.s"
.else
.include "sparks.s"
.endif
.include "raster.s"
.include "particles.s"
.balign 4
.ifdef COMPACT
sine: .incbin "tables.bin",0,512
knot: .incbin "tables.bin",4224
.ifdef TURBO
| The nebula uses four planes. Its upper half holds math and paint tables.
| The final image area is scratch until the flower is transposed.
.equ transpose,fields+4*IMG+65792
.equ paintmem,transpose+2048
.equ latebuf,fields+5*IMG
.equ wideshift,pcm+397952+TABLEPAD
.equ roots,pcm+416832+TABLEPAD
.equ cache,pcm+216064
.else
.equ transpose,scratch+6*IMG
.endif
.ifdef WARP
| Code, image models and the audio tables share the LZ stream.
pics: .incbin "warp/models.bin"
.balign 4
tape: .incbin "sparse.bin",0,1024
vectors: .incbin "compact/detail.bin"
imagebits: .incbin "warp/paint.bin"
audio_data: .incbin "sparse.bin",1024
.else
vectors: .incbin "compact/detail.bin"
rects: .incbin "compact/rects.bin"
.ifdef TURBO
tape: .incbin "sparse.bin"
.else
tape: .incbin "compact/tape.bin"
.endif
.endif
.ifdef FAST
.balign 8
.long 0
.else
.balign 4
.endif
.else
sine: .incbin "tables.bin",0,768
.ifndef SILENT
steps: .incbin "tables.bin",768,2048
.endif
shift: .incbin "tables.bin",2816
.equ transpose,ring+16384
.equ fades,sine+512
.equ sections,shift+384
.equ perspective,sections+512
.equ knot,perspective+512
inks: .incbin "inks.bin"
packed: .incbin "light.bin"
.balign 4
.ifndef SILENT
pulse: .incbin "pulse.bin"
pulseEnd:
.endif
.balign 4
.endif
fields:
