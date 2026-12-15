.text
.p2align 2
.globl _master
_master:
    dup     v5.4s, v0.s[0]
    // Soft saturation denominator: 1 + .36 * abs(sample).
    movz    w8, #0x51ec
    movk    w8, #0x3eb8, lsl #16
    dup     v6.4s, w8
    fmov    v7.4s, #1.0
    fmov    v4.4s, #0.8125
    cbz     w1, 2f
1:
    ldr     q0, [x0]
    fmul    v0.4s, v0.4s, v5.4s
    fabs    v2.4s, v0.4s
    mov     v3.16b, v7.16b
    fmla    v3.4s, v2.4s, v6.4s
    fdiv    v0.4s, v0.4s, v3.4s
    fmul    v0.4s, v0.4s, v4.4s
    str     q0, [x0], #16
    subs    w1, w1, #4
    b.ne    1b
2:
    ret
