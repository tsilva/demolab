| Decode each field to linear bytes, then transpose 8 pixels at once.
| The sound ring and the Copper lists are scratch until playback starts.
init:
 | Generate the lane masks in temporary space above the rANS table.
 lea transpose,a0
 moveq #0,d0
1:
 move.w d0,d1
 moveq #7,d2
2:
 move.b d1,d3
 and.b #1,d3
 move.b d3,(a0)+
 lsr.w #1,d1
 dbra d2,2b
 addq.b #1,d0
 bne 1b
 lea packed,a0
 lea fields,a5
 moveq #5,d7
nextfield:
 move.l (a0)+,d6
 move.w (a0)+,d5
 subq.w #1,d5
 lea ring,a2
1:
 move.b (a0)+,d0
 move.w (a0)+,d1
 moveq #0,d2
2:
 move.w d0,(a2)+
 move.w d1,(a2)+
 move.l d2,(a2)+
 addq.w #1,d2
 cmp.w d1,d2
 blo 2b
 dbra d5,1b
 lea ring,a2
 lea scratch,a1
 move.l (a0)+,d0
 moveq #11,d5
 moveq #0,d4
3:
 move.w d0,d1
 and.w #2047,d1
 lea (a2,d1.w*8),a3
 add.b 1(a3),d4
 move.b d4,(a1)+
 lsr.l d5,d0
 mulu.w 2(a3),d0
 add.l 4(a3),d0
4:
 cmp.l #65536,d0
 bhs 5f
 lsl.l #8,d0
 move.b (a0)+,d0
 bra 4b
5:
 subq.l #1,d6
 bne 3b
 lea scratch+IMG,a4
 cmpa.l a4,a1
 bhs 7f
 cmp.w #2,d7
 beq braidcopy
 lea -1(a1),a3
6:
 move.b -(a3),(a1)+
 cmpa.l a4,a1
 blo 6b
 bra 7f
braidcopy:
 | A third turn shifts cylinder 0 to cylinder 2. Carry neutral inks
 | through unmodified. Row 207 is padding outside the strip sampler.
 lea scratch,a3
8:
 move.b (a3)+,d0
 cmp.b #64,d0
 blo 9f
 sub.b #64,d0
 cmp.b #64,d0
 bhs 9f
 add.b #192,d0
9:
 move.b d0,(a1)+
 cmpa.l a4,a1
 blo 8b
7:
 lea scratch,a1
 lea transpose,a2
 moveq #0,d0
 move.w #PLANE-1,d6
8:
 move.b (a1)+,d0
 move.l (a2,d0.w*8),d2
 move.l 4(a2,d0.w*8),d3
 .rept 7
 add.l d2,d2
 add.l d3,d3
 move.b (a1)+,d0
 or.l (a2,d0.w*8),d2
 or.l 4(a2,d0.w*8),d3
 .endr
 lea 3*PLANE(a5),a3
 move.b d2,(a3)
 lsr.w #8,d2
 move.b d2,2*PLANE(a5)
 swap d2
 move.b d2,PLANE(a5)
 lsr.w #8,d2
 move.b d2,(a5)+
 lea 4*PLANE(a3),a4
 move.b d3,(a4)
 lsr.w #8,d3
 move.b d3,-PLANE(a4)
 swap d3
 move.b d3,-2*PLANE(a4)
 lsr.w #8,d3
 move.b d3,-3*PLANE(a4)
 dbra d6,8b
 adda.l #7*PLANE,a5
 dbra d7,nextfield
 rts
