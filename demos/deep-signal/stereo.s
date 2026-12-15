// s0/s1 hold the dry stereo signal. x0 addresses a pair in the delay line.
// Feed the cross-channel echoes back into the line, then soft-limit the mix.
.text
.p2align 2
.globl _stereo
_stereo:
    ldp     s2, s3, [x0]
    fmov    s4, #0.375
    fmadd   s5, s3, s4, s0
    fmadd   s6, s2, s4, s1
    stp     s5, s6, [x0]
    fmov    s4, #0.3125
    fmadd   s0, s2, s4, s0
    fmadd   s1, s3, s4, s1
    fmov    s4, #1.0
    fmov    s7, #0.625
    fabs    s5, s0
    fabs    s6, s1
    fmadd   s5, s5, s7, s4
    fmadd   s6, s6, s7, s4
    fdiv    s0, s0, s5
    fdiv    s1, s1, s6
    stp     s0, s1, [x1]
    ret
