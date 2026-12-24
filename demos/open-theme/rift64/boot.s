| Amiga 1200 floppy bootstrap. Kickstart supplies ExecBase in a6.
| Return the DOS resident's init address in a0 and zero in d0.
    .text
    lea     dos(pc),a1
    jsr     -96(a6)                | FindResident
    tst.l   d0
    beq.s   no_dos
    movea.l d0,a0
    move.l  22(a0),-(sp)            | Resident.rt_Init

    lea     expansion(pc),a1
    moveq   #37,d0
    jsr     -552(a6)               | OpenLibrary
    tst.l   d0
    beq.s   start_dos
    movea.l d0,a1
    bset    #6,34(a1)              | EBF_SILENTSTART
    jsr     -414(a6)               | CloseLibrary

start_dos:
    movea.l (sp)+,a0
    moveq   #0,d0
    rts
no_dos:
    moveq   #-1,d0
    rts

dos:
    .asciz  "dos.library"
expansion:
    .asciz  "expansion.library"
