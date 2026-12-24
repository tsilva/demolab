| Graphics has a private stack independent of both playback and audio.
| 0 startup, 1 braid (Warp title), 2 nebula, 3 flower, 4 finished.
| Warp inserts 5 tunnel and 6 braid after the title.
.ifdef WARP
.equ petalbuf,pcm
.else
.equ petalbuf,pcm+254976
.endif
phasecode: .word 0
graphics: .long 0
.ifdef WARP
pollgfx:
 btst #0,0xdff005
 beq.s idle
 cmp.b #46,0xdff006
 blo.s idle
 tst.w phasecode
 bne.s 1f
idle:
 rts
1:
.else
pollgfx:
 tst.w phasecode
 beq.s idle
 move.l d0,-(sp)
 move.l 0xdff004,d0
 and.l #0x1ff00,d0
 cmp.l #0x12100,d0
 bhs.s 1f
 move.l (sp)+,d0
idle:
 rts
1:
 move.l (sp)+,d0
.endif
 movem.l d0-d7/a0-a6,-(sp)
 move.l sp,graphics
 bra yield
| One block provides 1.6 display ticks. Give graphics a slice only
| with at least 50 ticks in hand in Turbo or 13 in Warp.
refill:
 cmp.w #4,phasecode
 beq.s music
 move.w blocks(pc),d0
 mulu.w #8,d0
 move.w ticks(pc),d1
 mulu.w #5,d1
.ifdef WARP
 add.w #65,d1
.else
 add.w #250,d1
.endif
 cmp.w d1,d0
 blo.s music
 move.l sp,host
 tst.l graphics
 beq.s begin
 move.l graphics(pc),sp
 movem.l (sp)+,d0-d7/a0-a6
 rts
music:
 tst.l resume
 beq.s idle
 move.l sp,host
 move.l resume(pc),sp
 movem.l (sp)+,d0-d7/a0-a6
 rts

.ifdef WARP
begin:
 lea pcm+416000+TABLEPAD,sp
 move.w #1,phasecode
 movem.l painting(pc),d6-d7/a0/a4
 lea latebuf,a5
 bsr paint
 movem.l d6-d7/a0/a4,painting
 lea fields+IMG,a5
 lea latebuf,a0
 moveq #4,d7
 bsr nextfield
 move.w #5,phasecode
 bsr shaftjob
 lea fields+2*IMG,a5
 lea latebuf,a0
 moveq #3,d7
 bsr nextfield
 move.w #6,phasecode
 lea roots+128*4,a2
 move.l #65536,d4
1:
 move.l d4,d0
 bsr genroot
 move.l d0,(a2)+
 bsr pollgfx
 add.l #512,d4
 cmp.l #Q,d4
 bls 1b
 lea latebuf,a5
.else
begin:
 lea pcm+416000,sp
 move.w #1,phasecode
 lea latebuf,a5
.endif
 bsr makebraid
 lea fixbraid(pc),a0
 lea latebuf,a1
 bsr correct
 lea fields+3*IMG,a5
 lea latebuf,a0
 moveq #2,d7
 bsr nextfield
 move.w #2,phasecode
 movem.l painting(pc),d6-d7/a0/a4
 lea latebuf,a5
 bsr paint
 lea fields+4*IMG,a5
 lea latebuf,a0
 moveq #1,d7
 bsr nextfield
 move.w #3,phasecode
.ifdef WARP
 | Read ray pairs in ascending order. The advancing PCM cursor can
 | reuse the start of this cache once the corresponding rows are done.
 | Use already played PCM at offset zero for the final transpose.
.else
 | The ray pairs occupy future PCM bytes 216064..334791. Once used,
 | their space holds the indexed flower until the last transpose.
 | With 50 ticks buffered, PCM reaches the start of the cache around
 | tick 1300. The reference run finishes this job at tick 1238.
.endif
 lea cache,a4
 lea latebuf+8*384+8+32,a5
 lea -56(sp),sp
 move.l sp,a6
 moveq #96,d7
petrow:
 move.w #-152,d6
petpix:
 bsr pollgfx
 move.l (a4)+,R(a6)
 move.l R(a6),d0
.ifdef WARP
 bsr ln
 sub.l #2514375,d0
 move.l d0,d2
 sub.l #308000,d0
 bpl.s 2f
 moveq #0,d0
2:
 divu.l #322421,d0
 move.l d0,AX(a6)
 muls.l #322421,d0
 sub.l d0,d2
 move.l d2,Y(a6)
.else
 bsr ln
 move.l d0,Y(a6)
.endif
 move.l (a4)+,d0
 move.l d0,J(a6)
 tst.w d6
 beq.s 1f
 sub.l #PI,d0
 move.l d0,A(a6)
 bsr petal
 move.b d0,(a5)
1:
 move.l J(a6),d0
 neg.l d0
 move.l d0,A(a6)
 bsr pollgfx
 bsr petal
 move.w d6,d1
 neg.w d1
 move.b d0,(a5,d1.w*2)
 addq.l #1,a5
 addq.w #1,d6
 ble petpix
 lea 231(a5),a5
 dbra d7,petrow
 lea 56(sp),sp
 lea latebuf,a0
 lea petalbuf,a1
 move.w #10079,d0
1:
 move.l (a0)+,(a1)+
 move.w d0,d1
 and.w #63,d1
 bne.s 2f
 bsr pollgfx
2:
 dbra d0,1b
 lea fixpetal(pc),a0
 lea petalbuf,a1
 bsr correct
.ifdef WARP
 move.b #164,38*384+315(a1)
.endif
 lea fields+5*IMG,a5
 lea petalbuf,a0
 moveq #0,d7
 bsr nextfield
 move.w #4,phasecode
 bra yield
