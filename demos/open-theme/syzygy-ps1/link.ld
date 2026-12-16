ENTRY(_start)
SECTIONS {
 . = 0x80010000;
 .text : { *(.text.start) *(.text*) }
 .rodata : { *(.rodata*) *(.srodata*) }
 .data : { *(.data*) *(.sdata*) *(.got*) }
 .bss (NOLOAD) : { __bss_start = .; *(.bss*) *(.sbss*) *(COMMON) . += 4; . = ALIGN(4); __bss_end = .; }
 /DISCARD/ : { *(.MIPS.abiflags) *(.reginfo) *(.pdr) *(.comment) *(.note*) *(.eh_frame*) }
}
