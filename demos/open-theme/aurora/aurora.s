// AURORA / a tiny AArch64 terminal demoscene for macOS.
// Every rendered pixel and palette entry is generated at run time.

.section __TEXT,__text,regular,pure_instructions
.globl _main
.p2align 2

_main:
    stp x29, x30, [sp, #-64]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]

    mov w0, #1
    bl _isatty
    cbz w0, Lneed_tty

    mov w0, #2
    adrp x1, Lsignal@PAGE
    add x1, x1, Lsignal@PAGEOFF
    bl _signal
    mov w0, #15
    adrp x1, Lsignal@PAGE
    add x1, x1, Lsignal@PAGEOFF
    bl _signal

    // Darwin TIOCGWINSZ = 0x40087468.
    mov w0, #1
    movz w1, #0x7468
    movk w1, #0x4008, lsl #16
    adrp x2, _winsize@PAGE
    add x2, x2, _winsize@PAGEOFF
    bl _ioctl
    adrp x19, _state@PAGE
    add x19, x19, _state@PAGEOFF
    adrp x8, _winsize@PAGE
    add x8, x8, _winsize@PAGEOFF
    ldrh w9, [x8, #2]
    ldrh w10, [x8]
    cbz w9, Ldefault_size
    cbz w10, Ldefault_size
    sub w9, w9, #2
    sub w10, w10, #2
    mov w11, #80
    cmp w9, w11
    csel w9, w9, w11, lo
    mov w11, #30
    cmp w10, w11
    csel w10, w10, w11, lo
    cmp w9, #40
    b.lo Ltoo_small
    cmp w10, #16
    b.lo Ltoo_small
    b Lsize_ready
Ldefault_size:
    mov w9, #64
    mov w10, #22
Lsize_ready:
    str w9, [x19, #16]     // cell width
    str w10, [x19, #20]    // cell height
    lsr w11, w9, #1
    str w11, [x19, #24]    // pixel center x
    str w10, [x19, #28]    // pixel center y

    bl Lpalette
    mov w0, #1
    adrp x1, Lenter@PAGE
    add x1, x1, Lenter@PAGEOFF
    mov w2, #18
    bl _write

    mov w19, #0
Lframe_loop:
    adrp x20, _state@PAGE
    add x20, x20, _state@PAGEOFF
    scvtf s0, w19
    adrp x8, Lconstants@PAGE
    add x8, x8, Lconstants@PAGEOFF
    ldr s1, [x8, #12]
    fmul s0, s0, s1
    str s0, [x20, #8]
    mov w8, #112
    udiv w8, w19, w8
    str w8, [x20, #12]
    bl Lcenters
    bl Lrender
    bl Ltitle
    mov w0, #33000
    bl _usleep
    add w19, w19, #1
    cmp w19, #560
    b.lo Lframe_loop
    bl Lrestore
    mov w0, #0
    b Ldone

Lneed_tty:
    mov w0, #2
    adrp x1, Ltty_message@PAGE
    add x1, x1, Ltty_message@PAGEOFF
    mov w2, #49
    bl _write
    mov w0, #1
    b Ldone
Ltoo_small:
    mov w0, #2
    adrp x1, Lsmall_message@PAGE
    add x1, x1, Lsmall_message@PAGEOFF
    mov w2, #42
    bl _write
    mov w0, #1
Ldone:
    ldp x19, x20, [sp, #16]
    ldp x21, x22, [sp, #32]
    ldp x23, x24, [sp, #48]
    ldp x29, x30, [sp], #64
    ret

Lsignal:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    bl Lrestore
    mov w0, #0
    bl __exit

Lrestore:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    mov w0, #1
    adrp x1, Lleave@PAGE
    add x1, x1, Lleave@PAGEOFF
    mov w2, #18
    bl _write
    ldp x29, x30, [sp], #16
    ret

// Generate 256 true color foreground and background ANSI escapes.
Lpalette:
    stp x29, x30, [sp, #-80]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
    mov w19, #0
    adrp x20, _fgpal@PAGE
    add x20, x20, _fgpal@PAGEOFF
    adrp x21, _bgpal@PAGE
    add x21, x21, _bgpal@PAGEOFF
Lpalette_loop:
    scvtf s0, w19
    adrp x8, Lconstants@PAGE
    add x8, x8, Lconstants@PAGEOFF
    ldr s1, [x8]
    fmul s0, s0, s1
    str s0, [sp, #64]
    bl Lchannel
    mov w22, w0
    ldr s0, [sp, #64]
    adrp x8, Lconstants@PAGE
    add x8, x8, Lconstants@PAGEOFF
    ldr s1, [x8, #4]
    fadd s0, s0, s1
    bl Lchannel
    mov w23, w0
    ldr s0, [sp, #64]
    adrp x8, Lconstants@PAGE
    add x8, x8, Lconstants@PAGEOFF
    ldr s1, [x8, #8]
    fadd s0, s0, s1
    bl Lchannel
    mov w24, w0
    add w8, w19, #64
    mov w9, #320
    mul w22, w22, w8
    udiv w22, w22, w9
    mul w23, w23, w8
    udiv w23, w23, w9
    mul w24, w24, w8
    udiv w24, w24, w9

    mov x0, x20
    mov w1, #20
    adrp x2, Lfgfmt@PAGE
    add x2, x2, Lfgfmt@PAGEOFF
    sub sp, sp, #32
    stp x22, x23, [sp]
    str x24, [sp, #16]
    bl _snprintf
    add sp, sp, #32
    mov x0, x21
    mov w1, #20
    adrp x2, Lbgfmt@PAGE
    add x2, x2, Lbgfmt@PAGEOFF
    sub sp, sp, #32
    stp x22, x23, [sp]
    str x24, [sp, #16]
    bl _snprintf
    add sp, sp, #32
    add x20, x20, #20
    add x21, x21, #20
    add w19, w19, #1
    cmp w19, #256
    b.lo Lpalette_loop
    ldp x19, x20, [sp, #16]
    ldp x21, x22, [sp, #32]
    ldp x23, x24, [sp, #48]
    ldp x29, x30, [sp], #80
    ret

Lchannel:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    bl _sinf
    mov w8, #127
    scvtf s1, w8
    fmul s0, s0, s1
    mov w8, #128
    scvtf s1, w8
    fadd s0, s0, s1
    fcvtzs w0, s0
    ldp x29, x30, [sp], #16
    ret

// Two moving attractors, updated once per frame.
Lcenters:
    stp x29, x30, [sp, #-16]!
    mov x29, sp
    adrp x9, _state@PAGE
    add x9, x9, _state@PAGEOFF
    ldr s0, [x9, #8]
    bl _sinf
    adrp x9, _state@PAGE
    add x9, x9, _state@PAGEOFF
    fmov s1, #0.75
    fmul s0, s0, s1
    str s0, [x9, #44]
    ldr s0, [x9, #8]
    bl _cosf
    adrp x9, _state@PAGE
    add x9, x9, _state@PAGEOFF
    fmov s1, #0.75
    fmul s0, s0, s1
    str s0, [x9, #48]
    ldr s0, [x9, #8]
    fmov s1, #1.5
    fmul s0, s0, s1
    bl _sinf
    adrp x9, _state@PAGE
    add x9, x9, _state@PAGEOFF
    fmov s1, #-1.0
    fmul s0, s0, s1
    str s0, [x9, #52]
    ldr s0, [x9, #8]
    fmov s1, #1.5
    fmul s0, s0, s1
    bl _cosf
    adrp x9, _state@PAGE
    add x9, x9, _state@PAGEOFF
    fmov s1, #0.75
    fmul s0, s0, s1
    str s0, [x9, #56]
    ldp x29, x30, [sp], #16
    ret

// Append one 19-byte palette escape. x0=index, x1=table, x2=destination.
Lappend_color:
    mov x8, #20
    madd x8, x0, x8, x1
    ldp x9, x10, [x8]
    stp x9, x10, [x2]
    ldrh w9, [x8, #16]
    strh w9, [x2, #16]
    ldrb w9, [x8, #18]
    strb w9, [x2, #18]
    add x0, x2, #19
    ret

Lrender:
    stp x29, x30, [sp, #-64]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
    adrp x19, _state@PAGE
    add x19, x19, _state@PAGEOFF
    adrp x20, _framebuffer@PAGE
    add x20, x20, _framebuffer@PAGEOFF
    mov w8, #27
    strb w8, [x20], #1
    mov w8, #'['
    strb w8, [x20], #1
    mov w8, #'H'
    strb w8, [x20], #1
    mov w21, #0
Lrow_loop:
    mov w22, #0
Lcol_loop:
    mov w0, w22
    lsl w1, w21, #1
    bl Lpixel
    adrp x1, _fgpal@PAGE
    add x1, x1, _fgpal@PAGEOFF
    mov x2, x20
    bl Lappend_color
    mov x20, x0

    mov w0, w22
    lsl w1, w21, #1
    add w1, w1, #1
    bl Lpixel
    adrp x1, _bgpal@PAGE
    add x1, x1, _bgpal@PAGEOFF
    mov x2, x20
    bl Lappend_color
    mov x20, x0
    mov w8, #0xe2
    strb w8, [x20], #1
    mov w8, #0x96
    strb w8, [x20], #1
    mov w8, #0x80
    strb w8, [x20], #1
    add w22, w22, #1
    ldr w8, [x19, #16]
    cmp w22, w8
    b.lo Lcol_loop
    mov w8, #13
    strb w8, [x20], #1
    mov w8, #10
    strb w8, [x20], #1
    add w21, w21, #1
    ldr w8, [x19, #20]
    cmp w21, w8
    b.lo Lrow_loop
    adrp x8, _framebuffer@PAGE
    add x8, x8, _framebuffer@PAGEOFF
    sub x22, x20, x8
    mov w0, #1
    mov x1, x8
    mov x2, x22
    bl _write
    ldp x19, x20, [sp, #16]
    ldp x21, x22, [sp, #32]
    ldp x23, x24, [sp, #48]
    ldp x29, x30, [sp], #64
    ret

// x0=horizontal pixel, x1=vertical pixel. Returns an 8-bit palette index.
Lpixel:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x19, [sp, #16]
    adrp x19, _state@PAGE
    add x19, x19, _state@PAGEOFF
    scvtf s0, w0
    ldr w8, [x19, #24]
    scvtf s1, w8
    fsub s0, s0, s1
    adrp x8, Lconstants@PAGE
    add x8, x8, Lconstants@PAGEOFF
    ldr s2, [x8, #12]
    fmul s0, s0, s2
    str s0, [x19]
    scvtf s0, w1
    ldr w8, [x19, #28]
    scvtf s1, w8
    fsub s0, s0, s1
    fmul s0, s0, s2
    str s0, [x19, #4]
    ldr s1, [x19]
    fmul s1, s1, s1
    fmul s2, s0, s0
    fadd s1, s1, s2
    fsqrt s1, s1
    str s1, [x19, #32]
    ldr w8, [x19, #12]
    cmp w8, #1
    b.eq Lplasma
    cmp w8, #2
    b.eq Lmetaballs
    cmp w8, #3
    b.eq Lkaleidoscope
    b Lwormhole

Lwormhole:
    ldr s0, [x19, #4]
    ldr s1, [x19]
    bl _atan2f
    str s0, [x19, #36]
    ldr s1, [x19, #32]
    fmov s2, #0.25
    fadd s1, s1, s2
    fmov s0, #8.0
    fdiv s0, s0, s1
    ldr s1, [x19, #8]
    fmov s2, #1.5
    fmul s1, s1, s2
    fsub s0, s0, s1
    ldr s1, [x19, #36]
    fmov s2, #4.0
    fmul s1, s1, s2
    fadd s0, s0, s1
    bl _sinf
    str s0, [x19, #40]
    ldr s0, [x19, #32]
    fmov s1, #8.0
    fmul s0, s0, s1
    ldr s1, [x19, #8]
    fmov s2, #2.0
    fmul s1, s1, s2
    fsub s0, s0, s1
    bl _sinf
    ldr s1, [x19, #40]
    fadd s0, s0, s1
    b Lindex_2waves

Lplasma:
    ldr s0, [x19]
    fmov s1, #3.0
    fmul s0, s0, s1
    ldr s1, [x19, #8]
    fadd s0, s0, s1
    bl _sinf
    str s0, [x19, #40]
    ldr s0, [x19, #4]
    fmov s1, #3.0
    fmul s0, s0, s1
    ldr s1, [x19, #8]
    fsub s0, s0, s1
    bl _sinf
    ldr s1, [x19, #40]
    fadd s0, s0, s1
    str s0, [x19, #40]
    ldr s0, [x19]
    ldr s1, [x19, #4]
    fadd s0, s0, s1
    fmov s1, #2.0
    fmul s0, s0, s1
    ldr s1, [x19, #8]
    fmov s2, #0.5
    fmul s1, s1, s2
    fadd s0, s0, s1
    bl _sinf
    ldr s1, [x19, #40]
    fadd s0, s0, s1
    str s0, [x19, #40]
    ldr s0, [x19, #32]
    fmov s1, #5.0
    fmul s0, s0, s1
    ldr s1, [x19, #8]
    fsub s0, s0, s1
    bl _sinf
    ldr s1, [x19, #40]
    fadd s0, s0, s1
    fmov s1, #0.5
    fmul s0, s0, s1
    b Lindex_2waves

Lmetaballs:
    ldr s0, [x19]
    ldr s1, [x19, #44]
    fsub s0, s0, s1
    fmul s0, s0, s0
    ldr s1, [x19, #4]
    ldr s2, [x19, #48]
    fsub s1, s1, s2
    fmadd s0, s1, s1, s0
    fmov s1, #0.25
    fadd s0, s0, s1
    fmov s1, #1.0
    fdiv s0, s1, s0
    str s0, [x19, #40]
    ldr s0, [x19]
    ldr s1, [x19, #52]
    fsub s0, s0, s1
    fmul s0, s0, s0
    ldr s1, [x19, #4]
    ldr s2, [x19, #56]
    fsub s1, s1, s2
    fmadd s0, s1, s1, s0
    fmov s1, #0.25
    fadd s0, s0, s1
    fmov s1, #1.0
    fdiv s0, s1, s0
    ldr s1, [x19, #40]
    fadd s0, s0, s1
    fmov s1, #4.0
    fmul s0, s0, s1
    ldr s1, [x19, #8]
    fmov s2, #2.0
    fmul s1, s1, s2
    fsub s0, s0, s1
    bl _sinf
    fmov s1, #2.0
    fmul s0, s0, s1
    b Lindex_2waves

Lkaleidoscope:
    ldr s0, [x19, #4]
    ldr s1, [x19]
    bl _atan2f
    str s0, [x19, #36]
    fmov s1, #8.0
    fmul s0, s0, s1
    ldr s1, [x19, #32]
    fmov s2, #6.0
    fmul s1, s1, s2
    fadd s0, s0, s1
    ldr s1, [x19, #8]
    fmov s2, #3.0
    fmul s1, s1, s2
    fsub s0, s0, s1
    bl _sinf
    str s0, [x19, #40]
    ldr s0, [x19, #32]
    fmov s1, #10.0
    fmul s0, s0, s1
    ldr s1, [x19, #8]
    fmov s2, #2.0
    fmul s1, s1, s2
    fsub s0, s0, s1
    bl _sinf
    ldr s1, [x19, #40]
    fadd s0, s0, s1
    b Lindex_2waves

Lindex_2waves:
    mov w8, #60
    scvtf s1, w8
    fmul s0, s0, s1
    mov w8, #128
    scvtf s1, w8
    fadd s0, s0, s1
    ldr s1, [x19, #8]
    fmov s2, #4.0
    fmul s1, s1, s2
    fadd s0, s0, s1
    fcvtzs w0, s0
    and w0, w0, #255
    ldr x19, [sp, #16]
    ldp x29, x30, [sp], #32
    ret

Ltitle:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    adrp x8, _state@PAGE
    add x8, x8, _state@PAGEOFF
    ldr w9, [x8, #12]
    adrp x10, Ltitles@PAGE
    add x10, x10, Ltitles@PAGEOFF
    ldr x1, [x10, x9, lsl #3]
    str x1, [sp, #16]
    mov x0, x1
    bl _strlen
    mov x2, x0
    mov w0, #1
    ldr x1, [sp, #16]
    bl _write
    ldp x29, x30, [sp], #32
    ret

.section __TEXT,__cstring,cstring_literals
Lenter: .asciz "\033[?1049h\033[?25l\033[2J"
Lleave: .asciz "\033[0m\033[?25h\033[?1049l"
Lfgfmt: .asciz "\033[38;2;%03d;%03d;%03dm"
Lbgfmt: .asciz "\033[48;2;%03d;%03d;%03dm"
Ltty_message: .asciz "AURORA needs an interactive true-color terminal.\n"
Lsmall_message: .asciz "AURORA needs a terminal at least 42 x 18.\n"
Ltitle0: .asciz "\033[1;2H\033[1;97;40m  A U R O R A  /  SIGNAL FOUND  \033[0m"
Ltitle1: .asciz "\033[1;2H\033[1;97;40m  A U R O R A  /  PLASMA BREATHES  \033[0m"
Ltitle2: .asciz "\033[1;2H\033[1;97;40m  A U R O R A  /  GRAVITY DANCES  \033[0m"
Ltitle3: .asciz "\033[1;2H\033[1;97;40m  A U R O R A  /  SYMMETRY BREAKS  \033[0m"
Ltitle4: .asciz "\033[1;2H\033[1;97;40m  A U R O R A  /  ONE EXECUTABLE. INFINITE SKY.  \033[0m"

.section __DATA,__const
.p2align 2
Lconstants: .float 0.024543693, 2.0943951, 4.1887902, 0.0625
.p2align 3
Ltitles: .quad Ltitle0, Ltitle1, Ltitle2, Ltitle3, Ltitle4

.comm _state, 64, 4
.comm _winsize, 8, 2
.comm _fgpal, 5120, 4
.comm _bgpal, 5120, 4
.comm _framebuffer, 110000, 4
