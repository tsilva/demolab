; SYZYGY / 48.  3.5 MHz, single screen, one bit of audio.
; Cold data below 8000h. All music, loops and stack run in upper RAM.
org 0x6000
incbin "tables.bin"
start:
 di
 ld (oldsp+1),sp
 ld sp,0xfffe
 push iy
 exx
 push hl
 exx
 ld a,i
 ld (oldi+1),a
 xor a
 out (254),a
 ld hl,0x4000
 ld de,0x4001
 ld (hl),a
 ld bc,6911
 ldir
 ld hl,0xfe00
 ld de,0xfe01
 ld (hl),0xfd
 ld bc,256
 ldir
 ld a,201
 ld (0xfdfd),a
 ld a,0xfe
 ld i,a
 im 2
 exx
 ld hl,0
 ld de,0
 ld ix,0
 exx
 ld hl,0
 ld (clock),hl
 ld (row),hl
 ld (age),hl
 ld a,255
 ld (scene),a
 call rowstart
sync:
 ei
 halt
 di
frame:
 ld a,127
 in a,(254)
 rra
 jp nc,done
 call voices
 ld a,(loadleft)
 or a
 jr z,render
 call wipe
 jr tick
render:
 ld a,(scene)
 cp 2
 jr z,tiles
 cp 3
 jr z,tiles
 call fields
 jr tick
tiles:
 call tunnel
tick:
 ld hl,(age)
 inc hl
 ld (age),hl
 ld hl,subtick
 inc (hl)
 ld hl,(clock)
 ld de,1024
 add hl,de
 ld de,6010
 or a
 sbc hl,de
 jr nc,newrow
 add hl,de
 ld (clock),hl
 jp sync
newrow:
 ld (clock),hl
 ld hl,(row)
 inc hl
 ld (row),hl
 ld a,h
 cp 4
 jr z,done
 call rowstart
 jp sync

done:
 xor a
 out (254),a
 ld bc,0
oldi:
 ld a,63
 ld i,a
 im 1
 exx
 pop hl
 exx
 pop iy
oldsp:
 ld sp,0
 ei
 ret

; The score clock advances by 1024/6010 sixteenths per interrupt.
rowstart:
 xor a
 ld (subtick),a
 ld hl,(row)
 ld d,h
 ld e,l
 add hl,hl
 add hl,de
 ld de,0xc100
 add hl,de
 ld a,(hl)
 ld (arpeggio),a
 inc hl
 ld a,(hl)
 ld (bass),a
 inc hl
 ld a,(hl)
 ld (lead),a
 ld hl,(row)
 add hl,hl
 ld a,h
 cp 6
 jr nz,which
 ld a,l
 cp 128
 jr c,crys
 cp 192
 jr nc,crys
 and 56
 rrca
 rrca
 rrca
 ld e,a
 ld d,0
 ld hl,cuts
 add hl,de
 ld a,(hl)
 jr which
crys:
 ld a,6
which:
 ld hl,scene
 cp (hl)
 ret z
 ld (hl),a
 ld e,a
 ld d,0
 ld hl,images
 add hl,de
 ld a,(hl)
 ld (frompage+1),a
 ld hl,0
 ld (age),hl
 ld a,4
 ld (loadleft),a
 ld iy,0xd000
 ret
cuts: db 2,3,1,5,2,4,3,1
images: db 0x60,0xe8,0,0,0xf0,0x70,0x80,0x90

; Alternate registers carry three independent phase accumulators. The
; shorter pulse slot voices the arpeggio, the long one combines bass and lead.
tone:
 exx
 ex af,af'
stepa:
 ld bc,0
 add hl,bc
 ld a,h
noisemix:
 nop
 nop
duty1:
 cp 0
 sbc a,a
 and 16
 out (254),a
 ex de,hl
stepb:
 ld bc,0
 add hl,bc
 ex de,hl
stepc:
 ld bc,0
 add ix,bc
 db 0xdd,0x7c
duty3:
 cp 0
 sbc a,a
 ld b,a
 ld a,d
duty2:
 cp 0
 sbc a,a
 or b
 and 16
 out (254),a
 ex af,af'
 exx
 ret
pitch:
 and 127
 add a,a
 ld e,a
 ld d,0
 ld hl,notes
 add hl,de
 ld e,(hl)
 inc hl
 ld d,(hl)
 ret
voices:
 ld a,(subtick)
 ld c,a
 ld b,0
 ld a,(arpeggio)
 call pitch
 ld (stepa+1),de
 ld hl,0
 ld (noisemix),hl
 ld hl,pluck
 add hl,bc
 ld a,(arpeggio)
 or a
 jr z,quietarp
 ld a,(hl)
quietarp:
 ld (duty1+1),a
 ld a,(arpeggio)
 bit 7,a
 jr nz,snare
 ld a,(lead)
 bit 7,a
 jr z,tonal
 ld a,c
 cp 1
 jr nc,tonal
snare:
 ld a,c
 cp 3
 jr nc,tonal
 ld hl,0x5fed
 ld (noisemix),hl
 ld a,64
 ld (duty1+1),a
tonal:
 ld a,(bass)
 call pitch
 ld a,(bass)
 bit 7,a
 jr z,normal
 ld hl,kicks
 add hl,bc
 add hl,bc
 ld e,(hl)
 inc hl
 ld d,(hl)
 ld a,106
 jr low
normal:
 or a
 jr z,low
 ld hl,body
 add hl,bc
 ld a,(hl)
low:
 ld (stepb+1),de
 ld (duty2+1),a
 ld a,(lead)
 call pitch
 ld (stepc+1),de
 ld a,(lead)
 and 127
 jr z,rest
 ld hl,melody
 add hl,bc
 ld a,(hl)
rest:
 ld (duty3+1),a
 ret
pluck: db 94,71,55,40,30,17
body: db 56,48,42,37,35,28
melody: db 72,66,59,48,39,30
kicks: dw 1780,950,690,570,510,475
notes: incbin "notes.bin"

; Clear the attributes while a new scene is being staged. 32 lines per frame.
wipe:
 dec a
 ld (loadleft),a
 cp 3
 jr nz,copybegin
 ld (unblank+1),sp
 ld sp,0x5a80
 ld hl,0
 ld b,16
black:
 push hl
 push hl
 push hl
 push hl
 push hl
 push hl
 push hl
 push hl
 push hl
 push hl
 push hl
 push hl
 push hl
 push hl
 push hl
 push hl
 djnz black
unblank:
 ld sp,0
 xor a
 ld (line),a
copybegin:
 ld a,32
 ld (remaining),a
copyrow:
 ld a,(line)
 ld l,a
 inc a
 ld (line),a
 ld h,0xda
 ld e,(hl)
 inc h
 ld d,(hl)
frompage:
 ld a,0
 or a
 ld hl,empty
 jr z,copyblank
 ld h,a
 ld a,(line)
 dec a
 bit 7,h
 jr z,copydirect
 bit 6,h
 jr z,copydirect
 bit 6,a
 jr z,copydirect
 xor 127
copydirect:
 ld l,a
 ld a,h
 ld h,0
 add hl,hl
 add hl,hl
 add hl,hl
 add hl,hl
 add hl,hl
 add a,h
 ld h,a
copyblank:
 include "load.inc"
 ld bc,16
 add iy,bc
 ld hl,remaining
 dec (hl)
 jp nz,copyrow
 ld a,(loadleft)
 or a
 ret nz
 ld iy,0xd000
 ret
empty: defs 32,0

; Perspective tile mapper. BC indexes the phase map, HL reads the atlas
; down a column, DE follows the Spectrum's interleaved bitmap rows.
tunnel:
 ld a,(age)
 and 3
 ld l,a
 add a,a
 add a,a
 ld (ty),a
 ld a,l
 rrca
 ld c,a
 xor 128
 and 128
 ld e,a
 ld a,c
 and 1
 ld b,a
 ld a,(scene)
 add a,a
 add a,0xa0
 add a,b
 ld b,a
 ld a,(age)
 and 252
 add a,a
 add a,a
 ld (tphase+1),a
 ld a,4
 ld (remaining),a
tilerow:
 ld a,(ty)
 add a,4
 and 24
 add a,64
 ld d,a
tile:
 ld a,(bc)
 inc bc
tphase:
 add a,0
 ld l,a
 ld h,0xb8
 push de
 include "tile.inc"
 ld a,d
 rrca
 rrca
 rrca
 add a,79
 ld d,a
 ld a,(hl)
 ld (de),a
 pop de
 inc e
 call tone
 ld a,e
 and 31
 jp nz,tile
 ld hl,ty
 inc (hl)
 ld hl,remaining
 dec (hl)
 jr nz,tilerow
 ret

; Field maps carry spatial phase in the high nibble and material in the low.
fields:
 ld a,(scene)
 cp 1
 jr z,curves
 cp 4
 jr z,curves
 ld a,(age)
 and 1
 ld d,a
 ld e,0
 ld a,64
 ld (remaining),a
 call setfilm
 jr paint
curves:
 ld a,(age)
 and 3
 rrca
 and 128
 ld e,a
 ld a,(age)
 rrca
 and 1
 ld d,a
 ld a,32
 ld (remaining),a
paint:
 ld hl,0x5880
 add hl,de
 ld b,h
 ld c,l
 ld a,(scene)
 add a,0xb0
 ld h,a
 ld a,(scene)
 add a,a
 add a,0xa0
mapbase:
 add a,0
 add a,d
 ld d,a
 ld a,(age)
 and 248
 add a,a
 ld (phase0+1),a
 ld (phase1+1),a
 ld (phase2+1),a
 ld (phase3+1),a
 ld a,(scene)
 cp 7
 jr nz,brightfield
 ld a,(row)
 cp 222
 jr c,brightfield
 ld h,0xb2
brightfield:
colors:
 include "colors.inc"
 defs 19,0
 call tone
count:
 ld a,(remaining)
 dec a
 ld (remaining),a
 jp nz,colors
 ld a,(scene)
 cp 1
 jr z,vector
 cp 4
 jp nz,film
vector:
 call shape
 ld a,48
 ld (remaining),a
dot:
 ld e,(iy+0)
 ld d,(iy+1)
 call pixel
 ld a,b
du:
 add a,5
 ld b,a
 ld l,a
sx:
 ld h,0xcd
 ld d,(hl)
 ld a,c
dv:
 add a,5
 ld c,a
 ld l,a
sx2:
 ld h,0xce
 ld a,(hl)
 add a,d
 add a,128
 ld (iy+0),a
 ld e,a
 defs 11,0
 call tone
 ld a,b
yp:
 add a,64
 ld l,a
sy:
 ld h,0xce
 ld d,(hl)
 ld a,c
yq:
 add a,64
 ld l,a
sy2:
 ld h,0xcf
 ld a,(hl)
 add a,d
 add a,64
 ld d,a
 ld (iy+1),a
 inc iy
 inc iy
 call pixel
 defs 13,0
 call tone
 ld a,(remaining)
 dec a
 ld (remaining),a
 jp nz,dot
 push iy
 pop hl
 ld a,h
 cp 0xd6
 ret c
 ld iy,0xd000
 ret
pixel:
 ld h,0xd8
 ld l,e
 ld a,(hl)
 inc h
 ld e,(hl)
 ld l,d
 inc h
 or (hl)
 inc h
 ld h,(hl)
 ld l,a
 ld a,(hl)
 xor e
 ld (hl),a
 ret
shape:
 ld a,(scene)
 cp 1
 jr z,armillary
 cp 4
 jr z,flower
 jr flower
armillary:
 ; Sweep four sets of different radii in opposite directions.
 ld a,(age)
 and 3
 add a,0xcd
 cp 0xd0
 jr nz,radius
 ld a,0xce
radius:
 ld (sx+1),a
 ld a,0xce
 ld (sx2+1),a
 ld a,5
 ld (du+1),a
 ld (dv+1),a
 ld a,(age)
 ld b,a
 and 3
 rrca
 rrca
 add a,b
 ld c,a
 ld l,a
 ld h,0xce
 ld a,(hl)
 add a,64
 ld (yp+1),a
 ld a,b
 add a,a
 sub c
 ld l,a
 ld a,(hl)
 add a,192
 ld (yq+1),a
 ret
flower:
 ld a,0xcd
 ld (sx+1),a
 ld a,5
 ld (du+1),a
 ld a,30
 ld (dv+1),a
 ld a,(age)
 ld b,a
 add a,a
 ld l,a
 ld h,0xce
 ld c,(hl)
 ld a,64
 ld (yp+1),a
 ld (yq+1),a
 ld a,b
 and 1
 add a,0xce
 ld (sx2+1),a
 ld a,b
 add a,a
 add a,c
 ld c,a
 ret

clock: dw 0
row: dw 0
age: dw 0
scene: db 0
subtick: db 0
arpeggio: db 0
bass: db 0
lead: db 0
line: db 0
remaining: db 0
loadleft: db 0
ty: db 0
; Each raster pass refreshes 16 scanlines. The other half of the same
; frame updates a spatially phase-shifted paper/ink palette.
setfilm:
 xor a
 ld (mapbase+1),a
 ld (flip+1),a
 ld a,0xff
 ld (titleline+1),a
 ld a,(frompage+1)
 ld (film_base+1),a
 ld a,(age)
 and 7
 rlca
 rlca
 rlca
 rlca
 ld (line),a
 ld a,(age)
 and 248
 ld (wave_phase+1),a
 ld a,(scene)
 or a
 jr z,sunrise
 cp 5
 jr z,neon
 cp 6
 jr z,gem
 ld a,(row)
 cp 192
 jr c,water
 cp 252
 jr nc,water
 ld a,56
 ld (titleline+1),a
water:
 ld a,0xf9
 ld (wave_page+1),a
 ld a,16
 jr setfreq
sunrise:
 ld a,(row)
 cp 28
 jr c,solar
 cp 110
 jr nc,solar
 ld a,88
 ld (titleline+1),a
solar:
 ld a,0xf8
 ld (wave_page+1),a
 ld a,1
 jr setfreq
neon:
 ld a,(row)
 cp 184
 jr c,upright
 cp 237
 jr nc,upright
 ld a,0xe6-0xaa
 ld (mapbase+1),a
 ld a,127
 ld (flip+1),a
upright:
 ld a,0xf8
 ld (wave_page+1),a
 ld a,3
 jr setfreq
gem:
 ld a,0xfa
 ld (wave_page+1),a
 ld a,2
setfreq:
 ld (wave_stride+1),a
 ld b,a
 ld a,(line)
 ld c,a
 ld a,b
 cp 3
 jr z,triple
 cp 2
 ld a,c
 jr c,freqok
 jr z,double
 xor a
 jr freqok
triple:
 ld a,c
 add a,c
double:
 add a,c
freqok:
 ld (wave_index+1),a
 ret
film:
 ld a,16
 ld (remaining),a
raster:
 ld a,(line)
 ld l,a
 ld c,a
 ld h,0xda
 ld e,(hl)
 inc h
 ld d,(hl)
wave_index:
 ld a,0
wave_stride:
 add a,0
 ld (wave_index+1),a
wave_phase:
 add a,0
 ld l,a
wave_page:
 ld h,0xf8
 ld a,(hl)
 add a,c
 cp 128
 jr c,inframe
 ld a,c
inframe:
flip:
 xor 0
 ; 32-byte alignment, L selects the row within one 256-byte page.
 rrca
 rrca
 rrca
 ld h,a
 and 224
 ld l,a
 ld a,h
 and 15
film_base:
 add a,0
 ld h,a
 call tone
 include "eight.inc"
 push hl
 ld a,(line)
 ld b,a
titleline:
 sub 255
 cp 16
 jr nc,nocaption
 ld b,a
 ld a,(titleline+1)
 cp 255
 jr z,nocaption
 ld a,b
 rlca
 rlca
 rlca
 rlca
 ld l,a
 ld h,0xfb
nocaption:
 defs 5,0
 call tone
 include "eight.inc"
 defs 26,0
 call tone
 include "eight.inc"
 pop hl
 ld bc,16
 add hl,bc
 defs 18,0
 call tone
 include "eight.inc"
 ld hl,line
 inc (hl)
 ld hl,remaining
 dec (hl)
 jp nz,raster
 ld a,(titleline+1)
 cp 255
 ret z
 cp 56
 ld hl,0x59e8
 jr nz,textrow
 ld hl,0x5968
textrow:
 ld b,2
 ld a,71
labelrow:
 ld (hl),a
 inc l
 ld (hl),a
 inc l
 ld (hl),a
 inc l
 ld (hl),a
 inc l
 ld (hl),a
 inc l
 ld (hl),a
 inc l
 ld (hl),a
 inc l
 ld (hl),a
 inc l
 ld (hl),a
 inc l
 ld (hl),a
 inc l
 ld (hl),a
 inc l
 ld (hl),a
 inc l
 ld (hl),a
 inc l
 ld (hl),a
 inc l
 ld (hl),a
 inc l
 ld (hl),a
 ld de,17
 add hl,de
 djnz labelrow
 ret
endcode:
 defs 0xe600-$,0
 incbin "reverse.bin"
 incbin "ground.bin"

 incbin "waves.bin"
 incbin "type.bin"
