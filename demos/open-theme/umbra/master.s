// Planar stereo master. Four frames per vector, followed by a scalar tail.
.text
.p2align 2
.globl _master_bus
_master_bus:
    movi v4.4s, #27
    ucvtf v4.4s, v4.4s
    fmov v5.4s, #9.0
    fmov v6.4s, #3.0
    fneg v7.4s, v6.4s
    mov x3, x1
    mov w4, #2
Lchannel:
    mov x5, x0
    mov w6, w2
Lvector:
    cmp w6, #4
    b.lo Ltail
    ldr q0, [x5]
    fmax v0.4s, v0.4s, v7.4s
    fmin v0.4s, v0.4s, v6.4s
    fmul v1.4s, v0.4s, v0.4s
    fadd v2.4s, v1.4s, v4.4s
    mov v3.16b, v4.16b
    fmla v3.4s, v1.4s, v5.4s
    fmul v2.4s, v2.4s, v0.4s
    fdiv v0.4s, v2.4s, v3.4s
    str q0, [x5], #16
    sub w6, w6, #4
    b Lvector
Ltail:
    cbz w6, Lnext
    ldr s0, [x5]
    fmax s0, s0, s7
    fmin s0, s0, s6
    fmul s1, s0, s0
    fadd s2, s1, s4
    fmadd s3, s1, s5, s4
    fmul s2, s2, s0
    fdiv s0, s2, s3
    str s0, [x5], #4
    sub w6, w6, #1
    b Ltail
Lnext:
    mov x0, x3
    subs w4, w4, #1
    b.ne Lchannel
    ret
