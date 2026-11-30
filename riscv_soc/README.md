# rvsoc — RISC-V SoC around the hardened picorv32

A small RISC-V system built around the same picorv32 CPU that is hardened to GDSII in this
repository. It runs C firmware and is simulated twice: once with the RTL core, and once with the
**post-route gate-level netlist of the SKY130 chip**. The two runs must produce identical results.

The full write-up is in the [project report](../PROJECT_REPORT.md).

```
riscv_soc/
├── rtl/rvsoc.v          SoC: picorv32 + 16 KB RAM + UART + GPIO + TIMER + SIM_CTRL
├── fw/                  start.S, link.ld, main.c (self-checking firmware), makehex.py
├── tb/tb_rvsoc.v        testbench with a serial UART receiver and GPIO monitor
├── tb/gl_cells.v        simulation model of the custom sky130_vsdinv cell
├── run.sh               fw | rtl | gl | compare | all
├── plot_waves.py        UART/GPIO waveform figure from a VCD
└── results/             firmware listing, UART/GPIO logs (RTL and GL), comparison
```

## Run

```bash
# needs: riscv64-unknown-elf-gcc, iverilog (scripts/wsl_setup_riscv.sh), plus the OpenLane run "final"
bash riscv_soc/run.sh all
```

## Result

```
=== rvsoc: picorv32 RISC-V SoC (Sky130 hardened core) ===
gpio_in = 165 (0x000000a5)  [OK]
fib(24) = 46368 (0x0000b520)  [OK]
10! = 3628800 (0x00375f00)  [OK]
crc32("RISC-V on Sky130") = 301783946 (0x11fcdb8a)  [OK]
sorted: -21 -7 -2 0 3 5 11 19 27 42 64 88
sort ok = 1 (0x00000001)  [OK]
sort cycles = 2705
RESULT: PASS

[TB] SIM_CTRL = 0x00000001 -> PASS  (73436 cycles)

RTL and gate-level outputs are IDENTICAL (UART text, GPIO trace and cycle count)
```
