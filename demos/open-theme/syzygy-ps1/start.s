.set noreorder
.section .text.start,"ax",@progbits
.globl _start
_start:
    mtc0 $zero,$12
    lui $sp,0x801f
    ori $sp,$sp,0xff00
    la $t0,__bss_start
    la $t1,__bss_end
1:  sw $zero,0($t0)
    addiu $t0,$t0,4
    bne $t0,$t1,1b
    nop
    jal main
    nop
2:  b 2b
    nop
