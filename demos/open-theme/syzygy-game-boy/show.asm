; Syzygy / DMG. LCD stays on throughout, including scene changes.
DEF JOYP EQU $ff00
DEF LCDC EQU $ff40
DEF STAT EQU $ff41
DEF SCY  EQU $ff42
DEF SCX  EQU $ff43
DEF LY   EQU $ff44
DEF DMA  EQU $ff46
DEF BGP  EQU $ff47
DEF OBP  EQU $ff48

SECTION "Entry", ROM0[$100]
    nop
    jp Start
    ds $150 - @, 0

SECTION "Animation state", WRAM0[$c000]
ShadowOAM: ds 160
Frame: ds 1
Step: ds 2
Substep: ds 1
Scene: ds 1
Loading: ds 1
Source: ds 2
Target: ds 2
FirstMap: ds 2
MapIndex: ds 1
MapPage: ds 1
Animated: ds 1
Phase: ds 1
Keys: ds 1
Paused: ds 1
Scroll: ds 1

SECTION "DMA", HRAM[$ff80]
Transfer: ds 10

SECTION "Playback", ROM0
Start:
    di
    ld sp,$dfff
    call VBlank
    xor a
    ldh [LCDC],a
    ld hl,ShadowOAM
    ld b,0
.clear
    ld [hli],a
    dec b
    jr nz,.clear
    ld hl,$9800
    ld bc,2048
.blank
    ld a,$80
    ld [hli],a
    dec bc
    ld a,b
    or c
    jr nz,.blank
    ld de,SpriteTiles
    ld hl,$8000
    ld b,224
    call Copy
    ld de,DMACode
    ld hl,Transfer
    ld b,DMACode.end-DMACode
    call Copy
    ld a,$ff
    ldh [BGP],a
    ld a,$81
    ldh [LCDC],a
    call Reset

Loop:
    call VBlank
    call Transfer
    call Input
    ld a,[Paused]
    and a
    jr z,.running
    ld a,[Loading]
    and a
    jr nz,Loop
    call Display
    jr .raster
.running
    ld a,[Substep]
    and a
    call z,Tick
    ld a,[Frame]
    inc a
    ld [Frame],a
    ld a,[Substep]
    inc a
    cp 7
    jr c,.store
    xor a
.store
    ld [Substep],a
    ld a,[Loading]
    and a
    jp nz,LoadScene
    call Display
    call Particles
    ld a,[Animated]
    and a
    jr z,.raster
    ; Vary the rate across each movement, speeding up into the cuts.
    ld a,[Phase]
    cp 96
    ld a,[Frame]
    jr nc,.fast
    and 3
    jr .advance
.fast
    and 1
.advance
    call z,DrawMap
.raster
    call Raster
    jp Loop

VBlank:
    ldh a,[LY]
    cp 144
    jr nc,VBlank
.wait
    ldh a,[LY]
    cp 144
    jr c,.wait
    ret

DMACode:
    ld a,HIGH(ShadowOAM)
    ldh [DMA],a
    ld a,40
.wait
    dec a
    jr nz,.wait
    ret
.end

Copy:
    ld a,[de]
    inc de
    ld [hli],a
    dec b
    jr nz,Copy
    ret

Input:
    ld a,$10
    ldh [JOYP],a
    REPT 4
        ldh a,[JOYP]
    ENDR
    cpl
    and $f
    ld b,a
    ld a,$30
    ldh [JOYP],a
    ld a,[Keys]
    cpl
    and b
    ld c,a
    ld a,b
    ld [Keys],a
    bit 2,c
    jp nz,Reset
    bit 3,c
    ret z
    ld a,[Paused]
    xor 1
    ld [Paused],a
    ld a,0
    jr nz,.volume
    ld a,$ff
.volume
    ldh [$ff25],a
    ret

Reset:
    xor a
    ld [Step],a
    ld [Step+1],a
    ld [Frame],a
    ld [Substep],a
    ld [Paused],a
    ldh [$ff26],a
    dec a
    ld [Scene],a
    ld a,$80
    ldh [$ff26],a
    ld a,$77
    ldh [$ff24],a
    ld a,$ff
    ldh [$ff25],a
    ld hl,$ff30
    ld de,Wave
    ld b,16
    call Copy
    ld a,$80
    ldh [$ff1a],a
    ldh [$ff11],a
    ld a,$40
    ldh [$ff16],a
    ret

; Each movement lasts 128 sixteenth notes. The eight single-beat
; intercuts in the crystal movement use the original scene order.
Tick:
    ld a,[Step]
    ld l,a
    ld a,[Step+1]
    ld h,a
    push hl
    add hl,hl
    add hl,hl
    ld de,Music
    add hl,de
    call Sound
    pop hl
    ld a,l
    and 127
    ld [Phase],a
    ld a,l
    add a
    ld a,h
    rla
    cp 6
    jr nz,.select
    ld a,[Phase]
    sub 64
    cp 32
    ld b,6
    jr nc,.crystal
    srl a
    srl a
    add LOW(Cuts)
    ld e,a
    adc HIGH(Cuts)
    sub e
    ld d,a
    ld a,[de]
    ld b,a
.crystal
    ld a,b
.select
    inc hl
    res 2,h
    ld b,a
    ld a,l
    ld [Step],a
    ld a,h
    ld [Step+1],a
    ld a,[Scene]
    cp b
    ret z
    ld a,b
    ld [Scene],a
    add a
    add a
    ld e,a
    ld d,0
    ld hl,Scenes
    add hl,de
    ld a,[hli]
    ld [$2000],a
    ld a,[hli]
    ld [Source],a
    ld a,[hli]
    ld [Source+1],a
    ld a,[hl]
    ld [Animated],a
    ld a,$88
    ld [Target+1],a
    xor a
    ld [Target],a
    ld [MapIndex],a
    ld a,4
    ld [Loading],a
    ret

Cuts: db 2,3,1,5,2,4,3,1
MACRO scene
    db BANK(\1)
    dw \1
    db \2
ENDM
Scenes:
    scene Dawn,0
    scene Orrery,1
    scene Transit,1
    scene Temple,1
    scene Bloom,1
    scene City,0
    scene Crystal,1
    scene Dusk,0

; Synchronize on the falling edge of mode 3. With OBJ disabled and
; SCX zero, HBlank plus the following OAM search fits eight bytes.
MACRO burst
.waitDraw\@
    ldh a,[STAT]
    and 3
    cp 3
    jr nz,.waitDraw\@
.waitBlank\@
    ldh a,[STAT]
    and 2
    jr nz,.waitBlank\@
    REPT \1
        ld a,[de]
        inc de
        ld [hli],a
    ENDR
ENDM

LoadScene:
    ld a,$ff
    ldh [BGP],a
    ld a,$81
    ldh [LCDC],a
    xor a
    ldh [SCX],a
    ld a,[Source]
    ld e,a
    ld a,[Source+1]
    ld d,a
    ld a,[Target]
    ld l,a
    ld a,[Target+1]
    ld h,a
    ld a,[Loading]
    dec a
    ld [Loading],a
    ld b,128
    jr nz,.stream
    ld b,64
    ld a,[Animated]
    and a
    jr z,.stream
    ld b,32
.stream
    burst 8
    dec b
    jr nz,.stream
    ld a,l
    ld [Target],a
    ld a,h
    ld [Target+1],a
    ld a,e
    ld [Source],a
    ld a,d
    ld [Source+1],a
    ld a,[Loading]
    and a
    jp nz,Loop
    ld a,e
    ld [FirstMap],a
    ld a,d
    ld [FirstMap+1],a
    call DrawMap
    call Particles
    jp Loop

; Double-buffer 20 x 16 tile maps. Five-byte bursts leave enough
; time for sprite fetches on lines where ten objects overlap.
DrawMap:
    ld a,[MapPage]
    xor 8
    ld [MapPage],a
    rrca
    add $98
    ld h,a
    ld l,0
    ld a,[Source]
    ld e,a
    ld a,[Source+1]
    ld d,a
    ld b,16
.row
    REPT 4
        burst 5
    ENDR
    ld a,12
    add l
    ld l,a
    jr nc,.samePage
    inc h
.samePage
    dec b
    jp nz,.row
    ld a,[MapIndex]
    inc a
    cp 15
    jr c,.save
    ld a,[FirstMap]
    ld e,a
    ld a,[FirstMap+1]
    ld d,a
    xor a
.save
    ld [MapIndex],a
    ld a,e
    ld [Source],a
    ld a,d
    ld [Source+1],a
    ret

Display:
    ld a,[MapPage]
    or $83
    ldh [LCDC],a
    ld a,[Phase]
    ld b,a
    ld a,[Scene]
    and a
    jr nz,.ending
    ld a,b
    cp 4
    jr c,.dark
    cp 10
    jr c,.dim
    jr .normal
.ending
    cp 7
    jr nz,.normal
    ld a,b
    cp 125
    jr nc,.dark
    cp 116
    jr nc,.dim
.normal
    ld a,$1b
    jr .set
.dim
    ld a,$6f
    jr .set
.dark
    ld a,$bf
.set
    ldh [BGP],a
    ldh [OBP],a
    ld a,[Scene]
    cp 7
    jr nz,.pan
    ld a,[Phase]
    cp 60
    jr c,.pan
    ld a,$6f
    ldh [BGP],a
    ld a,[Phase]
    cp 77
    jr c,.pan
    ld a,$bf
    ldh [BGP],a
    ld a,[Phase]
    cp 105
    jr c,.pan
    ld a,$ff
    ldh [BGP],a
.pan
    ld a,[Frame]
    ld l,a
    ld h,HIGH(Sine)
    ld a,[Scene]
    cp 5
    jr z,.city
    and a
    jr z,.sun
    cp 7
    jr z,.sun
    ld a,[hl]
    ldh [SCX],a
    ld a,l
    add 64
    ld l,a
    ld a,[hl]
    sub 8
    ldh [SCY],a
    ret
.city
    ld a,[hl]
    ldh [SCX],a
    ld a,-8
    ldh [SCY],a
    ret
.sun
    xor a
    ldh [SCX],a
    ld a,[Phase]
    srl a
    srl a
    srl a
    ld b,a
    ld a,[Scene]
    and a
    ld a,b
    jr z,.rise
    cpl
    and 15
.rise
    sub 16
    ldh [SCY],a
    ret

Particles:
    xor a
    ld [Scroll],a
    ld hl,ShadowOAM
    ld a,[Scene]
    and a
    jr z,.opening
    cp 7
    jr nz,.hidden
    call .sunOffset
    ld a,[Phase]
    cp 77
    jr c,.hidden
    ld b,84
    jr .logo
.opening
    call .sunOffset
    ld a,[Phase]
    cp 27
    jr c,.hidden
    cp 106
    jr nc,.hidden
    ld b,122
    jr .logo
.hidden
    ld b,0
.logo
    ld c,48
    ld d,0
.letter
    ld a,b
    ld [hli],a
    ld a,c
    ld [hli],a
    add 8
    ld c,a
    ld a,d
    ld [hli],a
    xor a
    ld [hli],a
    inc d
    ld a,d
    cp 10
    jr c,.letter
    ld a,[Scene]
    add HIGH(Paths)
    ld d,a
    ld a,[Frame]
    add a
    ld e,a
    ld b,30
.dot
    ld a,[Scroll]
    ld c,a
    ld a,[de]
    sub c
    ld [hli],a
    inc e
    ld a,[de]
    ld [hli],a
    ld a,e
    add 25
    ld e,a
    ld a,b
    and 3
    add 10
    ld [hli],a
    xor a
    ld [hli],a
    dec b
    jr nz,.dot
    ret
.sunOffset
    ldh a,[SCY]
    add 8
    ld [Scroll],a
    ret

; Water ripples and road motion. Write
; scroll in HBlank so a line never changes halfway across.
Raster:
    ld a,[Scene]
    cp 5
    jr z,.road
    and a
    jr z,.water
    cp 7
    ret nz
.water
    ld a,[Frame]
    add a
    ld l,a
    ld h,HIGH(Sine)
    ld b,86
.line
    ldh a,[LY]
    cp b
    jr c,.line
    cp 136
    ret nc
    ld b,a
    inc b
    ld a,[hl]
    sra a
    ld c,a
    ld a,l
    add 37
    ld l,a
.wait
    ldh a,[STAT]
    and 2
    jr nz,.wait
    ld a,c
    ldh [SCX],a
    jr .line
.road
    ld b,93
    ld a,[Frame]
    and 31
    rrca
    rrca
    ld e,a
    and 7
    add HIGH(Road)
    ld d,a
    ld a,e
    and $c0
    ld e,a
    ld a,[Frame]
    ld l,a
    ld h,HIGH(Sine)
.roadLine
    ldh a,[LY]
    cp b
    jr c,.roadLine
    cp 136
    ret nc
    ld b,a
    inc b
    ld a,[hl]
    ld c,a
    ld a,l
    add 2
    ld l,a
.sync
    ldh a,[STAT]
    and 2
    jr nz,.sync
    ld a,c
    ldh [SCX],a
    ld a,[de]
    inc e
    ldh [SCY],a
    jr .roadLine

Sound:
    ld a,[hli]
    and a
    jr z,.arp
    add a
    ld e,a
    ld d,HIGH(Pulse)
    ld a,$83
    ldh [$ff12],a
    ld a,[de]
    ldh [$ff13],a
    inc e
    ld a,[de]
    or $80
    ldh [$ff14],a
.arp
    ld a,[hli]
    and a
    jr z,.bass
    add a
    ld e,a
    ld d,HIGH(Pulse)
    ld a,$51
    ldh [$ff17],a
    ld a,[de]
    ldh [$ff18],a
    inc e
    ld a,[de]
    or $80
    ldh [$ff19],a
.bass
    ld a,[hli]
    and a
    jr z,.drums
    add a
    ld e,a
    ld d,HIGH(Bass)
    xor a
    ldh [$ff1a],a
    ld a,$80
    ldh [$ff1a],a
    ld a,$20
    ldh [$ff1c],a
    ld a,[de]
    ldh [$ff1d],a
    inc e
    ld a,[de]
    or $80
    ldh [$ff1e],a
.drums
    ld a,[hl]
    and a
    jr z,.fade
    add a
    ld e,a
    ld d,0
    ld hl,Noise
    add hl,de
    ld a,[hli]
    ldh [$ff21],a
    ld a,[hl]
    ldh [$ff22],a
    ld a,$80
    ldh [$ff23],a
.fade
    ld a,[Step+1]
    cp 3
    jr nz,.full
    ld a,[Step]
    cp 232
    jr c,.full
    cpl
    srl a
    srl a
    ld b,a
    swap a
    or b
    ldh [$ff24],a
    and a
    ret nz
    ldh [$ff1c],a
    ret
.full
    ld a,$77
    ldh [$ff24],a
    ret

Noise: db 0,0,$b1,$65,$92,$35,$51,$15,$31,$13,$61,$34,$84,$55
Wave: INCBIN "wave.bin"
SpriteTiles: INCBIN "sprites.bin"
Dusk: INCBIN "dusk.bin"
Music: INCBIN "music.bin"

SECTION "Lookup tables", ROM0, ALIGN[8]
Paths: INCBIN "paths.bin"
Road: INCBIN "road.bin"
Sine: INCBIN "sine.bin"
Pulse: INCBIN "pulse.bin"
Bass: INCBIN "bass.bin"

SECTION "Celestial", ROMX, BANK[1]
Orrery: INCBIN "orrery.bin"
Bloom: INCBIN "bloom.bin"
SECTION "Corridors", ROMX, BANK[2]
Transit: INCBIN "transit.bin"
Temple: INCBIN "temple.bin"
SECTION "Landscapes", ROMX, BANK[3]
Crystal: INCBIN "crystal.bin"
Dawn: INCBIN "dawn.bin"
City: INCBIN "city.bin"
