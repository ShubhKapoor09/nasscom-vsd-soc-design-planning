# Reset entry for rvsoc: set up the stack, clear .bss, run main(), report its return value.
    .section .text.start
    .global _start
_start:
    li   sp, 0x4000            # top of the 16 KB RAM
    la   t0, _bss_start
    la   t1, _bss_end
1:  bgeu t0, t1, 2f
    sw   zero, 0(t0)
    addi t0, t0, 4
    j    1b
2:  call main
    li   t0, 0x40000000        # SIM_CTRL: main() returns 1 on PASS
    sw   a0, 0(t0)
3:  j    3b
