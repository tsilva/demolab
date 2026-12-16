        org $f800
Start
        sei
        cld
        ldx #0
        txa
Clear
        dex
        txs
        pha
        bne Clear
        ldx #$ff
        txs
        lda #2
        sta VBLANK
        jmp Sync
Overscan
        lda #36
        sta TIM64T
        lda SWCHB
        lsr
        bcc Restart
        inc ticks
        bne TickOK
        inc ticks+1
TickOK
        inc subtick
; Add 1024 / 7200 of a music row per frame, exact integer remainder.
        clc
        lda age+1
        adc #4
        sta age+1
        lda age
        sec
        sbc #<7200
        tay
        lda age+1
        sbc #>7200
        bcc NoNote
        sta age+1
        sty age
        lda #0
        sta subtick
        inc beat
        bne NoNote
        inc beat+1
        lda beat+1
        cmp #4
        bcc NoNote
Restart
        ldx #$0b
        lda #0
RestartLoop
        sta ticks,x
        dex
        bpl RestartLoop
NoNote
        lda INTIM
        bne NoNote
Sync
        lda #2
        sta WSYNC
        sta VSYNC
        sta WSYNC
        sta WSYNC
        sta WSYNC
        lda #0
        sta VSYNC
        lda #43
        sta TIM64T
        jsr Music
; Drift two constellations against the playfield, pulsing on the beat.
        lda #$10
        sta $20
        lda #$f0
        sta $21
        lda #2
        sta $04
        lda #1
        sta $05
        lda subtick
        eor #7
        ora #$88
        sta $06
        lda beat
        and #$06
        ora #$08
        sta $07
        lda ticks
        and #1
        bne Static
        sta WSYNC
        sta $2a
Static
        lda beat
        asl
        lda beat+1
        rol
        sta part
        sta bank
        lda ticks
        lsr
        sta phase
        lda ticks+1
        lsr
        lda phase
        ror
        and #31
        sta frame
        lda part
        cmp #6
        bne Normal
        lda beat
        and #127
        cmp #64
        bcc Normal
        cmp #96
        bcs Normal
        sec
        sbc #64
        lsr
        lsr
        tax
        lda Cuts,x
        sta bank
Normal
        lda #0
        sta damp
        lda bank
        bne Motion
        lda beat
        and #127
        lsr
        lsr
        lsr
        sta frame
        jmp Pointers
Motion
        lda bank
        cmp #7
        bne Pointers
        lda #0
        sta bank
        lda beat
        and #127
        lsr
        lsr
        lsr
        ora #16
        sta frame
Pointers
        lda frame
        jsr Address
        sta lp+1
        sty lp
        lda frame
        ldx bank
        beq Matched
        clc
        adc Offset,x
        and #31
Matched
        jsr Address
        sta rp+1
        sty rp
        ldx bank
        jmp Switch
Address
        pha
        and #3
        ror
        ror
        ror
        and #$c0
        tay
        pla
        lsr
        lsr
        ora #$f0
        rts
Offset  byte 0,3,0,0,4,2,1
Cuts    byte 2,3,1,5,2,4,3,1
Music
        lda beat
        sta ptr
        lda beat+1
        ora #$f0
        sta ptr+1
        ldx #0
Voice
        ldy #0
        lda (ptr),y
        sta AUDF0,x
        lsr
        lsr
        lsr
        lsr
        lsr
        tay
        lda Controls,y
        sta AUDC0,x
        tya
        asl
        asl
        asl
        ora subtick
        tay
        lda Envelope,y
        sta AUDV0,x
        lda Freqs,y
        bmi Tone
        sta AUDF0,x
Tone
        lda ptr+1
        clc
        adc #4
        sta ptr+1
        inx
        cpx #2
        bne Voice
        rts
Controls byte 0,4,12,6,14,6,8,8
Envelope
        byte 0,0,0,0,0,0,0,0
        byte 8,7,6,5,4,3,3,2
        byte 8,7,6,5,4,3,3,2
        byte 9,8,8,7,7,6,6,6
        byte 9,9,8,8,7,7,6,5
        byte 15,14,13,11,8,6,4,3
        byte 13,10,8,6,4,3,2,1
        byte 6,4,2,1,0,0,0,0
Freqs
        ds 40,$ff
        byte 4,8,12,15,16,17,18,19
        byte 4,7,8,6,9,10,13,15
        byte 0,1,0,0,0,0,0,0
        echo "score driver end",*
