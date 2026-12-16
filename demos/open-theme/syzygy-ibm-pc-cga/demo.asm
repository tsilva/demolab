; SYZYGY / CGA, 8088. The music interrupt is the master clock.
cpu 8086
org 100h
    cld
    mov ax,cs
    add ax,1400h
    cmp ax,[2]
    jbe start
    int 20h
start:
    mov ax,4
    int 10h
    mov ax,cs
    add ax,1000h
    mov [buf],ax
    mov es,ax
    xor di,di
    xor ax,ax
    mov cx,8192
    rep stosw
    cli
    mov es,ax
    mov ax,[es:20h]
    mov [old],ax
    mov ax,[es:22h]
    mov [old+2],ax
    mov word [es:20h],irq
    mov [es:22h],cs
    mov al,34h
    out 43h,al
    mov ax,17478
    out 40h,al
    mov al,ah
    out 40h,al
    sti
frame:
    mov ah,1
    int 16h
    jz play
    xor ah,ah
    int 16h
    cmp al,27
    je exit
play:
    mov ax,[ticks]
    cmp ax,8192
    jb draw
exit:
    cli
    xor ax,ax
    mov es,ax
    mov ax,[old]
    mov [es:20h],ax
    mov ax,[old+2]
    mov [es:22h],ax
    mov al,36h
    out 43h,al
    xor ax,ax
    out 40h,al
    out 40h,al
    in al,61h
    and al,0fch
    out 61h,al
    sti
    mov ax,3
    int 10h
    mov ax,4c00h
    int 21h
draw:
    mov [now],ax
    mov bx,ax
    mov cl,10
    shr bx,cl
    sub ax,6656
    cmp ax,256
    jae .normal
    mov cl,5
    shr ax,cl
    mov bx,ax
    mov bl,[cuts+bx]
.normal:
    mov [scene],bl
    shl bx,1
    mov ax,[fieldspos+bx]
    mov [base],ax
    ; Expand the eight ramps into two lookup tables, one per nibble.
    push ds
    pop es
    mov di,lut
    xor bx,bx
.ramp:
    mov ax,[now]
    shr ax,1
    shr ax,1
    mul byte [speeds+bx]
    and ax,15
    mov si,bx
    mov cl,5
    shl si,cl
    add si,colors
    add si,ax
    mov dx,16
    mov cl,4
.shade:
    lodsb
    cmp word [now],7584
    jb .intro
    push bx
    mov bx,[now]
    sub bx,7584
    mov cl,5
    shr bx,cl
    mov cl,4
    sub al,bl
    pop bx
    jnc .store
    xor al,al
    jmp short .store
.intro:
    cmp word [now],128
    jae .store
    mov ah,[now]
    shr ah,1
    shr ah,1
    shr ah,1
    sub ah,15
    add al,ah
    jc .store
    xor al,al
.store:
    mov [di+128],al
    shl al,cl
    stosb
    dec dx
    jnz .shade
    inc bx
    cmp bx,8
    jb .ramp
    mov es,[buf]
    mov di,800
    mov bp,800
    mov word [stride],80
    mov cl,[scene]
    mov al,04eh
    shr al,cl
    test al,1
    jz .zoom
    mov bp,7120
    mov word [stride],-80
.zoom:
    ; Symmetric vertical dolly, 8.8 fixed point. A small beat impulse
    ; in the corridor and skyline movements.
    mov bx,[now]
    shr bx,1
    and bx,255
    mov al,[sine+bx]
    xor ah,ah
    cmp cl,2
    jb .smooth
    cmp cl,6
    jae .smooth
    mov bx,[now]
    and bx,31
    shr bx,1
    xor bx,15
    add ax,bx
.smooth:
    mov bx,40
    mul bx
    mov [v],ax
    div bx
    neg ax
    add ax,256
    mov [dv],ax
    mov dx,80
    mov bx,lut
rows:
    mov al,[v+1]
    mov ah,80
    mul ah
    mov si,[base]
    add si,ax
    mov ax,[dv]
    add [v],ax
%assign x 0
%rep 40
    lodsb
    xlatb
    mov ah,al
    lodsb
    xlatb
    or al,ah
    mov bl,al
    mov al,[bx+256]
    mov [es:di+x],al
    mov al,[bx+512]
    mov [es:bp+79-x],al
    mov al,[bx+768]
    mov [es:di+8192+x],al
    mov al,[bx+1024]
    mov [es:bp+8192+79-x],al
    xor bl,bl
%assign x x+1
%endrep
    add di,80
    add bp,[stride]
    dec dx
    jz title
    jmp rows
title:
    mov ax,[now]
    mov di,62*80+20
    cmp ax,245
    jb blit
    cmp ax,900
    jb .show
    cmp ax,7700
    jb blit
    cmp ax,8150
    jae blit
    mov di,43*80+20
.show:
    mov si,logo
    mov dx,14
.line:
    mov cx,20
    rep movsw
    sub si,40
    add di,8192-40
    mov cx,20
    rep movsw
    sub di,8192-40
    test dl,1
    jnz .advance
    sub si,40
.advance:
    dec dx
    jnz .line
blit:
    push ds
    push es
    pop ds
    mov ax,0b800h
    mov es,ax
    xor di,di
    xor si,si
    mov cx,8192
    rep movsw
    pop ds
    jmp frame
irq:
    push ax
    push bx
    push ds
    push cs
    pop ds
    mov bx,[ticks]
    cmp bx,8192
    jae .quiet
    inc word [ticks]
    test bl,1
    jnz .chain
    shr bx,1
    mov bl,[tune+bx]
    xor bh,bh
    or bl,bl
    jz .quiet
    shl bx,1
    mov al,0b6h
    out 43h,al
    mov ax,[pit+bx]
    out 42h,al
    mov al,ah
    out 42h,al
    in al,61h
    or al,3
    out 61h,al
    jmp short .chain
.quiet:
    in al,61h
    and al,0fch
    out 61h,al
.chain:
    add word [remain],17478
    jc .bios
    mov al,20h
    out 20h,al
    pop ds
    pop bx
    pop ax
    iret
.bios:
    pop ds
    pop bx
    pop ax
    jmp far [cs:old]
old dd 0
buf dw 0
remain dw 0
ticks dw 0
now dw 0
base dw 0
v dw 0
dv dw 0
stride dw 0
scene db 0
cuts db 2,3,1,5,2,4,3,1
speeds db 0,1,-1,1,-2,2,1,-1
fieldspos:
%assign i 0
%rep 8
dw fields+i*6400
%assign i i+1
%endrep
sine: incbin "sine.bin"
pit: incbin "pit.bin"
tune: incbin "tune.bin"
logo: incbin "logo.bin"
colors: incbin "colors.bin"
align 256,db 0
lut times 256 db 0
incbin "tiles.bin"
fields: incbin "fields.bin"
