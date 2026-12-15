| The high two bitplanes hold native-resolution geometry.
embellish:
 bsr stars
 lea sine(pc),a5
 move.l back(pc),a0
 lea 4*PLANE(a0),a0
 cmp.w #4,kind
 beq bloom
| Project a family of 12 gimbals. Each ring has a changing inclination,
| separate phase and two projected basis vectors in signed 1.7 format.
orrery:
 moveq #0,d7
ring:
 move.w local(pc),d0
 move.w d7,d1
 mulu.w #71,d1
 add.w d0,d1
 lsr.w #1,d1
 and.w #255,d1
 move.w (a5,d1.w*2),d3
 asr.w #2,d3
 add.w #20,d3
 and.w #255,d3
 move.w 128(a5,d3.w*2),d3
 move.w d7,d1
 mulu.w #7,d1
 add.w #23,d1
 move.w d0,d2
 lsr.w #3,d2
 add.w #105,d2
 cmp.w #620,d0
 blo 1f
 sub.w #620,d0
 add.w d0,d2
1:
 mulu.w d2,d1
 lsr.w #7,d1
 cmp.w #125,d1
 bls 2f
 move.w #125,d1
2:
 move.w d7,d0
 mulu.w #97,d0
 move.w local(pc),d2
 lsr.w #2,d2
 add.w d2,d0
 and.w #255,d0
 move.w (a5,d0.w*2),d6
 move.w 128(a5,d0.w*2),d4
 muls.w d1,d4
 muls.w d1,d6
 asr.w #7,d4
 asr.w #7,d6
 move.w d4,d5
 muls.w d3,d5
 asr.w #7,d5
 muls.w d6,d3
 asr.w #7,d3
 neg.w d3
 move.w d3,a3
 move.w d7,-(sp)
 move.w local(pc),d0
 btst #0,d7
 beq 3f
 neg.w d0
3:
 and.w #31,d0
 move.w d0,a4
 move.w #255,d7
4:
 move.w (a5,d7.w*2),d0
 move.w 128(a5,d7.w*2),d1
 move.w a3,d2
 muls.w d0,d2
 move.w d1,d3
 muls.w d4,d3
 add.w d3,d2
 asr.w #7,d2
 add.w #111,d2
 cmp.w #254,d2
 bhi 8f
 muls.w d5,d0
 muls.w d6,d1
 add.w d1,d0
 asr.w #7,d0
 add.w #72,d0
 cmp.w #126,d0
 bhi 8f
 lsl.w #5,d0
 move.w d2,d1
 lsr.w #3,d1
 add.w d1,d0
 lea (a0,d0.w),a1
 not.w d2
 move.w a4,d1
 add.w d7,d1
 and.w #15,d1
 beq 8f
 bset d2,(a1)
 bset d2,32(a1)
 cmp.w #4,d1
 bhi 6f
 bset d2,PLANE(a1)
 bset d2,PLANE+32(a1)
6:
 cmp.w #12,d1
 blo 7f
 bset d2,PLANE(a1)
7:
 subq.w #1,d2
 bset d2,(a1)
8:
 dbra d7,4b
 move.w (sp)+,d7
 bsr poll
 addq.w #1,d7
 cmp.w #12,d7
 blo ring
 rts
| The radial function spirals as the layer index advances. A small third
| harmonic over the five petals breaks reflection symmetry.
bloom:
 moveq #0,d7
petal:
 move.w local(pc),d0
 move.w d7,d1
 mulu.w #31,d1
 add.w d0,d1
 move.w d1,d6
 and.w #255,d6
 move.w (a5,d6.w*2),d2
 asr.w #2,d2
 add.w d2,d1
 and.w #255,d1
 move.w d1,a3
 move.w d7,d4
 mulu.w #3,d4
 add.w #16,d4
 move.w d7,d5
 addq.w #6,d5
 move.w local(pc),d6
 lsr.w #1,d6
 add.w d7,d6
 move.w d7,-(sp)
 move.w #255,d7
1:
 move.w d7,d0
 lsl.w #2,d0
 add.w d7,d0
 add.w a3,d0
 and.w #255,d0
 move.w (a5,d0.w*2),d1
 muls.w d5,d1
 asr.w #7,d1
 add.w d4,d1
 move.w d7,d0
 add.w d0,d0
 add.w d7,d0
 sub.w d6,d0
 and.w #255,d0
 move.w (a5,d0.w*2),d0
 asr.w #4,d0
 add.w d0,d1
 move.w (a5,d7.w*2),d0
 move.w 128(a5,d7.w*2),d2
 muls.w d1,d0
 muls.w d1,d2
 asr.w #7,d0
 asr.w #7,d2
 add.w #64,d0
 cmp.w #127,d0
 bhi 4f
 add.w #128,d2
 lsl.w #5,d0
 move.w d2,d1
 lsr.w #3,d1
 add.w d1,d0
 lea (a0,d0.w),a1
 not.w d2
 move.w d7,d3
 add.w d6,d3
 and.w #31,d3
 cmp.w #13,d3
 blo 2f
 bset d2,(a1)
2:
 cmp.w #21,d3
 bhi 4f
 bset d2,PLANE(a1)
4:
 dbra d7,1b
 move.w (sp)+,d7
 bsr poll
 addq.w #1,d7
 cmp.w #19,d7
 blo petal
 rts
stars:
 move.l back(pc),a0
 lea 5*PLANE(a0),a0
 move.w local(pc),d2
 lsr.w #2,d2
 move.w #213,d1
 move.w #106,d7
1:
 mulu.w #25173,d1
 add.w #13849,d1
 move.w d1,d0
 add.w d2,d0
 lsr.w #3,d0
 and.w #4095,d0
 move.w d1,d3
 add.w d2,d3
 not.w d3
 bset d3,(a0,d0.w)
 dbra d7,1b
 rts
