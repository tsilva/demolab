    processor 6502
step = $00
phase = $02
time = $04
scene = $06
last = $07
note = $08
ptr = $09
bank = $0b
tmp = $0c
angle = $0d
logo = $0e
scroll = $0f
timer = $10
wave = $11
base = $12
amp = $13
    org $c000
reset
    sei
    cld
    ldx #$ff
    txs
    inx
    stx $2000
    stx $2001
    stx $4010
    stx $4015
    lda #$40
    sta $4017
    bit $2002
    jsr vsync
    lda #0
.clear
    sta 0,x
    inx
    bne .clear
    jsr vsync
    lda #15
    sta $4015
    lda #8
    sta $4001
    sta $4005
    lda #$ff
    sta last
    sta note
main
    lda step+1
    cmp #4
    bcc go
    jsr vsync
    lda #0
    sta $2001
    sta $4015
forever
    jmp forever
go
    asl
    sta scene
    lda step
    bpl lower
    inc scene
lower
    lda scene
    cmp #6
    bne no_cut
    lda step
    cmp #64
    bcc no_cut
    cmp #96
    bcs no_cut
    lsr
    lsr
    tax
    lda cuts-16,x
    sta scene
no_cut
    lda #0
    sta logo
    lda scene
    beq intro
    cmp #7
    bne selected
    lda step
    cmp #198
    bcc selected
    cmp #253
    bcs selected
    jmp show
intro
    lda step
    cmp #32
    bcc selected
    cmp #110
    bcs selected
show
    inc logo
selected
    lda logo
    asl
    asl
    asl
    ora scene
    cmp last
    beq same
    sta last
    jsr vsync
    lda #0
    sta $2001
    jsr load
    jsr clock
same
    jsr music
    jsr animate
    jsr vsync
    lda #0
    sta $2003
    lda #2
    sta $4014
    lda #$3f
    sta $2006
    lda #0
    sta $2006
    ldx #0
.write
    lda $0300,x
    sta $2007
    inx
    cpx #32
    bne .write
    lda bank
    sta $2000
    lda scroll
    sta $2005
    lda #0
    sta $2005
    lda #$1e
    sta $2001
    jsr clock
    jmp main
vsync
    bit $2002
    bpl vsync
    rts
clock
    inc time
    bne .low
    inc time+1
.low
    lda phase+1
    clc
    adc #4
    sta phase+1
    cmp #$1c
    bcc .clockend
    bne .next
    lda phase
    cmp #$2c
    bcc .clockend
.next
    sec
    lda phase
    sbc #$2c
    sta phase
    lda phase+1
    sbc #$1c
    sta phase+1
    inc step
    bne .clockend
    inc step+1
.clockend
    rts
load
    lda scene
    lsr
    tax
    sta banks,x
    lda #0
    bcc .even
    lda #$18
.even
    sta bank
    lda #$20
    sta $2006
    lda #0
    sta $2006
    sta ptr
    lda scene
    asl
    asl
    clc
    adc #>maps
    sta ptr+1
    ldx #4
    ldy #0
.upload
    lda (ptr),y
    sta $2007
    iny
    bne .upload
    inc ptr+1
    dex
    bne .upload
    lda logo
    beq .exit
    lda #$22
    ldx scene
    beq .top
    lda #$21
.top
    sta $2006
    lda #$6a
    cpx #0
    beq .position
    lda #$ca
.position
    sta base
    sta $2006
    ldx #224
.line1
    stx $2007
    inx
    cpx #236
    bne .line1
    lda #$22
    ldy scene
    beq .second
    lda #$21
.second
    sta $2006
    lda base
    clc
    adc #32
    sta $2006
.line2
    stx $2007
    inx
    cpx #248
    bne .line2
.exit
    rts
music
    lda step
    cmp note
    bne .new
    lda timer
    beq .done
    dec timer
    lda timer
    ora #$30
    sta $400c
    lda amp
    beq .done
    dec amp
    lda amp
    ora #$70
    sta $4004
.done
    rts
.new
    sta note
    asl
    sta ptr
    lda step+1
    rol
    sta ptr+1
    asl ptr
    rol ptr+1
    lda ptr+1
    clc
    adc #>song
    sta ptr+1
    ldy #0
    lda (ptr),y
    asl
    tax
    lda #$b7
    cpx #0
    bne .mel
    lda #$b0
.mel
    sta $4000
    lda period,x
    sta $4002
    lda period+1,x
    sta $4003
    iny
    lda (ptr),y
    asl
    tax
    lda #7
    cpx #0
    bne .arp
    lda #0
.arp
    sta amp
    ora #$70
    sta $4004
    lda period,x
    sta $4006
    lda period+1,x
    sta $4007
    iny
    lda (ptr),y
    asl
    tax
    lda #$ff
    cpx #0
    bne .bass
    lda #$80
.bass
    sta $4008
    lda period,x
    sta $400a
    lda period+1,x
    sta $400b
    iny
    lda (ptr),y
    sta $400e
    tax
    lda drums,x
    sta timer
    ora #$30
    sta $400c
    lda #0
    sta $400f
    rts
animate
    lda scene
    asl
    asl
    asl
    asl
    tax
    lda time
    lsr
    lsr
    lsr
    and #3
    sta wave
    ldy #0
.pal
    lda palette,x
    sta $0300,y
    lda wave
    bne .shade
    lda #$30
    sta $0303,y
    lda palette+3,x
    sta $0302,y
    lda palette+2,x
    sta $0301,y
    jmp .advance
.shade
    lda palette+3,x
    sta $0303,y
    lda palette+2,x
    sta $0302,y
    lda palette+1,x
    sta $0301,y
.advance
    inx
    inx
    inx
    inx
    iny
    iny
    iny
    iny
    inc wave
    lda wave
    and #3
    sta wave
    cpy #16
    bne .pal
    lda logo
    beq .nostamp
    lda #$30
    sta $0303
    sta $0307
    sta $030b
    sta $030f
.nostamp
    ldx #15
.spal
    lda stars,x
    sta $0310,x
    dex
    bpl .spal
    ; Fade into the first landscape, then out to the title in space.
    lda scene
    bne .end
    lda step
    cmp #16
    bcs .camera
    lsr
    lsr
    eor #3
    jmp .fade
.end
    cmp #7
    bne .camera
    lda step
    cmp #210
    bcc .camera
    sec
    sbc #210
    lsr
    lsr
    lsr
    lsr
.fade
    asl
    asl
    asl
    asl
    sta tmp
    ldx #31
.fadeone
    lda $0300,x
    sec
    sbc tmp
    bcs .ok
    lda #15
.ok
    sta $0300,x
    dex
    bpl .fadeone
.camera
    ldx time
    lda sine,x
    lsr
    lsr
    lsr
    lsr
    lsr
    sta scroll
    lda scene
    cmp #2
    beq .fast
    cmp #3
    beq .fast
    cmp #6
    beq .fast
    lda time
    jmp .motion
.fast
    lda time
    asl
.motion
    sta angle
    ldx #0
.particle
    txa
    lsr
    lsr
    tay
    lda angle
    clc
    adc offsets,y
    sta tmp
    lda scene
    beq .sky
    cmp #7
    beq .sky
    cmp #5
    beq .sky
    cmp #2
    beq .ray
    cmp #3
    bne .orbit
.ray
    txa
    asl
    asl
    asl
    and #$e0
    sta base
    lda tmp
    lsr
    lsr
    and #31
    ora base
    tay
    lda rayx,y
    sec
    sbc scroll
    sta $0203,x
    lda rayy,y
    jmp .place
.orbit
    lda tmp
    tay
    lda sine,y
    sec
    sbc scroll
    sta $0203,x
    lda tmp
    clc
    adc #64
    sta tmp
    txa
    and #$c0
    lsr
    clc
    adc tmp
    tay
    lda sine,y
    lsr
    clc
    adc #52
    jmp .place
.sky
    lda positions,y
    sta $0203,x
    lda tmp
    eor #$ff
    lsr
    clc
    adc #20
.place
    sta $0200,x
    txa
    lsr
    lsr
    and #3
    sta $0202,x
    lda tmp
    lsr
    lsr
    lsr
    lsr
    lsr
    tay
    lda sizes,y
    sta $0201,x
    inx
    inx
    inx
    inx
    beq .finished
    jmp .particle
.finished
    rts
banks
    dc.b 0,1,2,3
cuts
    dc.b 2,3,1,5,2,4,3,1
sizes
    dc.b 248,249,250,251,253,251,250,249
drums
    dc.b 0,0,3,5,0,0,0,9,10,0,0,0,0,13
stars
    dc.b 15,$11,$21,$30,15,$04,$24,$34,15,$06,$27,$37,15,$12,$2c,$30
rayx
    incbin "rx.bin"
rayy
    incbin "ry.bin"
offsets
    incbin "offsets.bin"
positions
    incbin "positions.bin"
sine
    incbin "sin.bin"
period
    incbin "period.bin"
palette
    incbin "palette.bin"
    align 256
maps
    incbin "maps.bin"
song
    incbin "song.bin"
    org $fffa
    dc.w reset,reset,reset
