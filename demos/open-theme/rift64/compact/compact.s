.include "compact/polar.s"
.include "compact/braid.s"
.ifdef FAST
.ifdef WARP
.include "warp/image.s"
.else
.include "fast/image.s"
.endif
.else
.include "compact/image.s"
.endif
| The fixed-point approximations disagree with the original NumPy artwork
| at a few samples. Apply (offset, ink) pairs before mirroring and recoloring.
.ifdef WARP
generate:
 bra paintings
shaftjob:
 lea latebuf+8*384+8,a5
 bsr polar
 lea fixes(pc),a0
 lea latebuf,a1
 bsr correct
 move.b #4,26*384+71(a1)
 move.b #12,85*384+8(a1)
 | The shaft is invariant under a quarter turn. Rotate the corrected quadrant.
 lea latebuf+8*384+96,a0
 lea 192(a0),a1
 moveq #95,d1
1:
 move.l a1,a2
 moveq #95,d2
2:
 move.b (a0)+,(a2)
 lea 384(a2),a2
 dbra d2,2b
 lea 288(a0),a0
 subq.l #1,a1
 bsr pollgfx
 dbra d1,1b
 rts
.else
generate:
.ifdef FAST
 bsr warm
.endif
 lea scratch+2*IMG+8*384+8,a5
 bsr polar
.ifndef TURBO
 | The flower was adjacent to the tunnel for the shared polar pass.
 lea scratch+3*IMG,a0
 lea scratch+5*IMG,a1
 move.w #IMG/4-1,d0
1:
 move.l (a0)+,(a1)+
 dbra d0,1b
 lea scratch+3*IMG,a5
 bsr makebraid
.endif
 bsr paintings
 lea fixes(pc),a0
 lea scratch+2*IMG,a1
 bsr correct
.ifdef TURBO
 | The shaft is invariant under a quarter turn. Rotate the corrected quadrant.
 lea scratch+2*IMG+8*384+96,a0
 lea 192(a0),a1
 moveq #95,d1
1:
 move.l a1,a2
 moveq #95,d2
2:
 move.b (a0)+,(a2)
 lea 384(a2),a2
 dbra d2,2b
 lea 288(a0),a0
 subq.l #1,a1
 dbra d1,1b
 rts
.else
 lea scratch+3*IMG,a1
 bsr correct
 lea scratch+5*IMG,a1
.endif
.endif
correct:
 moveq #0,d0
 move.w (a0)+,d0
 cmp.w #-1,d0
 beq.s 1f
 move.b (a0)+,(a1,d0.l)
.ifdef TURBO
 bsr pollgfx
.endif
 bra.s correct
1:
 rts
.ifdef FAST
.ifdef TURBO
fixes: .incbin "fast/fix.bin",0,89
fixbraid: .incbin "fast/fix.bin",89,11
fixpetal: .incbin "fast/fix.bin",100
.else
fixes: .incbin "fast/fix.bin"
.endif
.else
fixes: .incbin "compact/fix.bin"
.endif
.balign 2
