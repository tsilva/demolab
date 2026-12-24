| Standard AmigaDOS boot block. Read the exact FFS data extents of the
| standalone Hunk before DOS starts, then continue the normal DOS boot.
| The two hunks are contiguous here. The shell can allocate them separately.
    .text
    movem.l d2-d7/a2-a6,-(sp)
    btst #1,297(a6)
    beq quit
    move.l a1,a5
    move.l #MEMSIZE,d0
.ifdef WARP
    | MEMF_CHIP only. Warp clears the opening buffer explicitly.
    moveq #2,d1
.else
    move.l #0x10002,d1
.endif
    jsr -198(a6)
    tst.l d0
    beq quit
    move.l d0,a4
    lea 48(a5),a0
    .rept 5
    move.l -(a0),-(sp)
    .endr
    move.l a4,a2
    lea spans(pc),a3
load:
    move.l (a3)+,d0
    beq run
    move.l d0,44(a5)
    move.l a2,40(a5)
    move.l (a3)+,36(a5)
    adda.l 36(a5),a2
    move.w #2,28(a5)
    move.l a5,a1
    jsr -456(a6)
    tst.b d0
    bne free
    bra.s load
run:
    | Refuse stale extents if someone rearranged the disk after packaging.
    move.l a4,a0
    move.w #WORDS-1,d1
    moveq #0,d0
1:
    add.l (a0)+,d0
    dbra d1,1b
    cmp.l #TOTAL,d0
    bne free
    lea 36(a4),a2
    move.l a2,a3
    adda.l #SIZE,a3
    addq.l #4,a3
reloc:
    move.l (a3)+,d1
    beq go
    move.l a2,d0
    tst.l (a3)+
    beq.s 1f
    add.l #BOUNDARY,d0
1:
    move.l (a3)+,d2
    add.l d0,(a2,d2.l)
    subq.l #1,d1
    bne.s 1b
    bra.s reloc
go:
    jsr -636(a6)
    jsr (a2)
free:
    move.l a4,a1
    move.l #MEMSIZE,d0
    jsr -210(a6)
    lea 28(a5),a0
    .rept 5
    move.l (sp)+,(a0)+
    .endr
quit:
    movem.l (sp)+,d2-d7/a2-a6
    .include "boot.s"
    .balign 2
spans:
    .incbin "spans.bin"
