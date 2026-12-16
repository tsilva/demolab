; SYZYGY / MC6809. BIOS calls expect the VIA direct page ($D0).
ticks   equ     $c880
step    equ     $c882
frac    equ     $c884
scene   equ     $c886
lift    equ     $c887
size    equ     $c888
flag    equ     $c889
gain    equ     $c88a
age     equ     $c88b
reg     equ     $c88c
amp     equ     $c88d
noise   equ     $c890
        org     $0000
        fcc     "g GCE 2026"
        fcb     $80
        fdb     $fd0d
        fcb     $f8,$50,20,-68
        fcc     "SYZYGY"
        fcb     $80,0
        jsr     $f272
        ldd     #0
        std     ticks
        std     step
        std     frac
        clr     age
loop    jsr     $f192
        jsr     score
        jsr     picture
        ldd     ticks
        addd    #1
        std     ticks
        cmpd    #6000
        bhs     finish
        ldd     frac
        addd    #1024
        cmpd    #6000
        blo     keep
        subd    #6000
        std     frac
        ldd     step
        addd    #1
        std     step
        clr     age
        bra     loop
keep    std     frac
        inc     age
        bra     loop
finish  jsr     $f272
idle    jsr     $f192
        bra     idle

picture ldd     step
        aslb
        rola
        sta     scene
        cmpa    #6
        bne     normal
        ldb     step+1
        subb    #64
        cmpb    #32
        bhs     normal
        lsrb
        lsrb
        ldx     #cuts
        lda     b,x
        sta     scene
normal  lda     #255
        sta     gain
        clr     lift
        ldb     ticks+1
        ldx     #scales
        abx
        lda     ,x
        sta     size
        lda     scene
        beq     rising
        cmpa    #7
        beq     setting
        ldb     ticks+1
        lsrb
        cmpa    #2
        beq     pose
        cmpa    #3
        beq     pose
        lsrb
        bra     pose
rising  ldb     step+1
        lsrb
        addb    #6
        stb     lift
        ldb     step+1
        cmpb    #16
        bhs     slow
        lslb
        lslb
        lslb
        lslb
        incb
        stb     gain
        bra     slow
setting ldb     step+1
        andb    #127
        lsrb
        negb
        addb    #71
        stb     lift
        ldb     step+1
        cmpb    #186
        blo     slow
        subb    #186
        cmpb    #62
        bhs     dark
        lslb
        lslb
        comb
        stb     gain
        bra     slow
dark    clr     gain
slow    ldb     ticks+1
        lsrb
        lsrb
        lda     scene
pose    andb    #15
        lsla
        lsla
        lsla
        lsla
        sta     flag
        orb     flag
        ldx     #frames
        aslb
        abx
        ldd     ,x
        ldx     #paths
        leax    d,x
        tst     gain
        beq     caption
        jsr     render
caption lda     scene
        beq     first
        cmpa    #7
        bne     done
        ldb     step+1
        cmpb    #198
        blo     done
        cmpb    #253
        bhs     done
        bra     stamp
first   ldb     step+1
        cmpb    #32
        blo     done
        cmpb    #108
        bhs     done
stamp   lda     #255
        sta     gain
        lda     #120
        sta     size
        ldx     #logo
; Intensity (bit 7 follows the sun), count-1, origin, signed relative vectors.
render  lda     ,x+
        beq     done
        sta     flag
        anda    #127
        ldb     gain
        mul
        inca
        jsr     $f2ab
        jsr     $f354
        lda     size
        sta     <$04
        ldd     1,x
        tst     flag
        bpl     fixed
        adda    lift
fixed   jsr     $f312
        lda     ,x
        sta     $c823
        leax    3,x
        jsr     $f3dd
        bra     render
done    rts

score   tst     age
        lbne    envelope
        ldd     step
        aslb
        rola
        addd    step
        leau    song,pcr
        leau    d,u
        clr     reg
        clr     noise
        ldy     #amp
voice   ldb     ,u+
        bpl     tone
        inc     noise
        andb    #127
tone    tstb
        beq     rest
        lda     #11
        tst     reg
        beq     volume
        lda     #10
        bra     volume
rest    clra
volume  sta     ,y+
        ldx     #periods
        aslb
        abx
        pshs    x
        ldb     1,x
        lda     reg
        jsr     $f256
        puls    x
        inc     reg
        ldb     ,x
        lda     reg
        jsr     $f256
        inc     reg
        lda     reg
        cmpa    #6
        blo     voice
envelope
        lda     #8
        ldb     amp
        jsr     $f256
        lda     #10
        ldb     amp+2
        jsr     $f256
        tst     noise
        beq     bell
        lda     age
        cmpa    #2
        bhs     bell
        ldd     #$0606
        jsr     $f256
        ldd     #$072a
        jsr     $f256
        ldd     #$090b
        jmp     $f256
bell    ldd     #$0738
        jsr     $f256
        ldb     amp+1
        beq     silent
        subb    age
silent  lda     #9
        jmp     $f256
cuts    fcb     2,3,1,5,2,4,3,1
periods includebin  "period.bin"
song    includebin  "music.bin"
scales  includebin  "scale.bin"
logo    includebin  "title.bin"
frames  includebin  "index.bin"
paths   includebin  "paths.bin"
        zmb     $8000-*
