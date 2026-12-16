; SYZYGY / Atari VCS. F4, NTSC, no expansion RAM.
; This kernel lives at the same address in all eight banks.
        processor 6502
VSYNC   = $00
VBLANK  = $01
WSYNC   = $02
COLUPF  = $08
COLUBK  = $09
PF0     = $0d
PF1     = $0e
PF2     = $0f
AUDC0   = $15
AUDF0   = $17
AUDV0   = $19
SWCHB   = $0282
INTIM   = $0284
TIM64T  = $0296

row     = $80
temp    = $81
nextL   = $82
nextR   = $83
ink     = $84
sky     = $85
lp      = $86
rp      = $88
phase   = $8a
bank    = $8b
ticks   = $8c
beat    = $8e
subtick = $90
ptr     = $91
age     = $93
frame   = $95
damp    = $96
part    = $97
flash   = $98
fx      = $99
ramp    = $a0
        include "player.asm"
        org $fe00
Switch
        lda $1ff4,x
; Copy a rolling copper gradient into zero page. Low bits are ignored by TIA.
        ldy phase
        ldx #63
Gradient
        lda $fc00,y
        sec
        sbc damp
        and #$fe
        sta ramp,x
        iny
        dex
        bpl Gradient
        ldy #63
        lda (lp),y
        tax
        lda (rp),y
        tay
        lda ramp+63
        sta ink
        lda #63
        sta row
Ready
        lda INTIM
        bne Ready
        sta VBLANK
        lda $fb00,x
        jmp Again
; PF0 .. PF2 reloads end at cycles 16/23/30 and 37/44/51 on line A.
; B and C use the same timing. No page crossings.
        MAC pixels
        lda $f800,x
        sta PF0
        lda $f900,x
        sta PF1
        lda $fa00,x
        sta PF2
        lda $f880,y
        sta PF0
        lda $f980,y
        sta PF1
        lda $fa80,y
        sta PF2
        ENDM
Again
        sta WSYNC
First
        sta COLUBK
        lda ink
        sta COLUPF
        pixels
        sty temp
        ldy row
        lda (lp),y
        sta nextL
        lda $ff00,y
        ldy temp
        sta WSYNC
        sta $1b
        sta $1c
        bit temp
        pixels
        ldy row
        lda (rp),y
        sta nextR
        lda ramp,y
        sta ink
        ldy temp
        sta WSYNC
        lda $fb80,x
        sta COLUPF
        nop
        pixels
        ldx nextL
        ldy nextR
        lda $fb00,x
        dec row
        bmi Finished
        jmp Again
Finished
        lda #0
        sta WSYNC
        sta $1b
        sta $1c
        sta PF0
        sta PF1
        sta PF2
        sta COLUBK
        lda #2
        sta VBLANK
        lda $1ffb
        jmp Overscan
        echo "kernel end",*
        org $ff00
        byte 0,0,0,4,0,0,0,0,0,0,0,128,0,0,0,0
        byte 0,0,1,0,0,0,0,0,0,32,0,0,0,0,0,0
        byte 0,0,0,0,0,4,0,0,0,0,0,0,0,64,0,0
        byte 0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0
        org $ffe8
Reset
        lda $1ffb
        jmp Start
        org $fffc
        word Reset,Reset
