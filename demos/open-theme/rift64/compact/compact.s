.include "compact/polar.s"
.include "compact/braid.s"
.ifdef FAST
.include "fast/image.s"
.else
.include "compact/image.s"
.endif
| The fixed-point approximations disagree with the original NumPy artwork
| at a few samples. Apply (offset, ink) pairs before mirroring and recoloring.
generate:
.ifdef FAST
 bsr warm
.endif
 lea scratch+2*IMG+8*384+8,a5
 bsr polar
 | The flower was adjacent to the tunnel for the shared polar pass.
 lea scratch+3*IMG,a0
 lea scratch+5*IMG,a1
 move.w #IMG/4-1,d0
1:
 move.l (a0)+,(a1)+
 dbra d0,1b
 lea scratch+3*IMG,a5
 bsr makebraid
 bsr paintings
 lea fixes(pc),a0
 lea scratch+2*IMG,a1
 bsr correct
 lea scratch+3*IMG,a1
 bsr correct
 lea scratch+5*IMG,a1
correct:
 moveq #0,d0
 move.w (a0)+,d0
 cmp.w #-1,d0
 beq.s 1f
 move.b (a0)+,(a1,d0.l)
 bra.s correct
1:
 rts
.ifdef FAST
fixes: .incbin "fast/fix.bin"
.else
fixes: .incbin "compact/fix.bin"
.endif
.balign 2
