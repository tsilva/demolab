| Reuse the unfilled bitplanes for interpolated functions. Preserve the
| polynomial cosine for the audio tables so every sample stays identical.
.ifdef TURBO
.equ waves,fields+4*IMG+40000
.else
.equ waves,fields
.endif
.equ logs,waves+4096*4+4
.equ angles,logs+1024*4+4
warm:
 lea waves,a1
 moveq #0,d4
1:
 move.l d4,d0
 lsl.l #4,d0
 mulu.l #6588397,d1:d0
 move.w d1,d0
 swap d0
 bsr slow
 move.l d0,(a1)+
 addq.w #1,d4
 cmp.w #4096,d4
 bls 1b
 moveq #1,d5
2:
 moveq #0,d4
3:
 move.l d4,d0
 lsl.l #8,d0
 lsl.l #2,d0
 lea logpoly(pc),a0
 tst.w d5
 bne.s 4f
 lea atanpoly(pc),a0
4:
 moveq #6,d3
 bsr poly
 move.l d0,(a1)+
 addq.w #1,d4
 cmp.w #1024,d4
 bls 3b
 dbra d5,2b
 move.l #64,d4
5:
 move.l d4,d0
 lsl.l #8,d0
 lsl.l #6,d0
 add.l #8192,d0
 bsr newton
 move.l d0,(a1)+
 addq.w #1,d4
 cmp.w #256,d4
 blo.s 5b
 rts
cosine:
 add.l #1647099,d0
sinus:
 | Use the fractional turns in the product to index a periodic wave.
 muls.l #42722830,d1:d0
 move.w d1,d0
 swap d0
 lsr.l #8,d0
 lsr.l #2,d0
 and.l #4194303,d0
 lea waves,a0
 bra.s lerp
atan:
 lea angles,a0
lerp:
 move.l d0,d1
 lsr.l #8,d1
 and.w #-4,d1
 adda.w d1,a0
 move.l (a0)+,d1
 move.l (a0),d2
 sub.l d1,d2
 and.w #1023,d0
 muls.w d2,d0
 add.l #512,d0
 asr.l #8,d0
 asr.l #2,d0
 add.l d1,d0
 rts
ln:
 bfffo d0{#0:#32},d3
 sub.w #11,d3
 bpl.s 1f
 neg.w d3
 lsr.l d3,d0
 neg.w d3
 bra.s 2f
1:
 lsl.l d3,d0
2:
.ifdef WARP
 ext.l d3
.else
 muls.w #1,d3
.endif
 muls.l #-726817,d3
 move.l d3,-(sp)
 sub.l #Q,d0
 lea logs,a0
 bsr lerp
 add.l (sp)+,d0
 rts
musiccos:
 add.l #1647099,d0
slow:
 divsl.l #6588397,d1:d0
 move.l d1,d0
 cmp.l #PI,d0
 ble.s 1f
 sub.l #6588397,d0
1:
 cmp.l #-PI,d0
 bge.s 2f
 add.l #6588397,d0
2:
 cmp.l #1647099,d0
 ble.s 3f
 neg.l d0
 add.l #PI,d0
3:
 cmp.l #-1647099,d0
 bge.s 4f
 neg.l d0
 sub.l #PI,d0
4:
 move.l d0,-(sp)
 product d0
 lea sinpoly(pc),a0
 moveq #3,d3
 bsr poly
 product (sp)+
 asr.l #4,d0
 rts
root:
.ifdef WARP
 cmp.l #Q/16,d0
 blo.s genroot
 cmp.l #Q,d0
 bhi.s genroot
 move.l d0,d1
 lsr.l #7,d1
 and.w #-4,d1
 lea roots,a0
 adda.w d1,a0
 move.l (a0)+,d1
 move.l (a0),d2
 sub.l d1,d2
 and.w #511,d0
 muls.w d2,d0
 asr.l #8,d0
 asr.l #1,d0
 add.l d1,d0
 rts
genroot:
.endif
 | Normalize to a 64..255 table index, then refine once in Warp or twice otherwise.
 bfffo d0{#0:#32},d1
 moveq #25,d2
 sub.w d1,d2
 and.w #-2,d2
 move.l d0,d3
 tst.w d2
 bmi.s 1f
 lsr.l d2,d3
 bra.s 2f
1:
 neg.w d2
 lsl.l d2,d3
 neg.w d2
2:
 lea angles+4100-256,a0
 move.l (a0,d3.w*4),d3
 asr.w #1,d2
 subq.w #7,d2
 bmi.s 1f
 lsl.l d2,d3
 bra.s 2f
1:
 neg.w d2
 lsr.l d2,d3
2:
.ifdef WARP
 move.l d0,d1
 moveq #12,d2
 lsr.l d2,d1
 swap d0
 clr.w d0
 lsl.l #4,d0
 divu.l d3,d1:d0
 add.l d3,d0
 lsr.l #1,d0
 rts
.else
 move.l d0,d2
 moveq #1,d1
 bra.s iterate
.endif
newton:
 | Newton steps for sqrt(d0/Q)*Q. The input is strictly positive.
 bfffo d0{#0:#32},d1
 moveq #53,d2
 sub.w d1,d2
 lsr.w #1,d2
 moveq #1,d3
 lsl.l d2,d3
 move.l d0,d2
 moveq #4,d1
iterate:
 move.w d1,-(sp)
1:
 move.l d2,d0
 moveq #12,d1
 lsr.l d1,d0
 move.l d0,d1
 move.l d2,d0
 swap d0
 clr.w d0
 lsl.l #4,d0
 divu.l d3,d1:d0
 add.l d0,d3
 lsr.l #1,d3
 subq.w #1,(sp)
 bpl 1b
 addq.l #2,sp
 move.l d3,d0
 rts
