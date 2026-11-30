# RISC-V Based System Design

### From instruction set to silicon: a RISC-V SoC whose CPU is implemented on the SkyWater 130 nm open PDK and verified running C firmware at gate level

**Programme:** NASSCOM FutureSkills Prime × VLSI System Design (VSD) — *Digital VLSI SoC Design and Planning*
**Author:** [@ShubhKapoor09](https://github.com/ShubhKapoor09)
**Repository:** https://github.com/ShubhKapoor09/nasscom-vsd-soc-design-planning
**Toolchain:** RISC-V GCC 13.2 · Icarus Verilog 12 · Yosys/ABC · OpenROAD · OpenSTA · Magic · KLayout · Netgen · ngspice — all open source
**PDF version:** [PROJECT_REPORT.pdf](PROJECT_REPORT.pdf)

---

## Abstract

This project designs a complete **RISC-V based system**. It covers the hardware architecture,
the software that runs on it, the physical implementation of the processor on a real
130 nm process, and evidence that the silicon-ready design executes RISC-V programs correctly.

The system, **rvsoc**, uses an RV32I **picorv32** CPU with 16 KB of RAM, a UART, GPIO and a
timer on a memory-mapped bus. Bare-metal C firmware is compiled with the RISC-V GNU toolchain and
runs a self-checking workload: Fibonacci, software multiply, CRC-32, a timed sort, and GPIO I/O.

The CPU core was taken from RTL to a **DRC-clean, LVS-clean GDSII layout** on the
**SkyWater SKY130** open PDK using the OpenLANE flow (0.314 mm², 100 MHz target, 0 routing violations).
The flow includes a **custom standard cell** (`sky130_vsdinv`) that was designed, characterised and
plugged into the flow; it was instantiated 97 times. Finally, the firmware was run on the
**post-route gate-level netlist of the hardened chip**. It produced **bit-identical UART output, GPIO
activity and cycle count** (73,436 cycles, PASS) to the RTL model. That shows the physical design
is a working RISC-V system, not only a layout.

## Contents

1. [Objectives](#1-objectives)
2. [System architecture](#2-system-architecture)
3. [The RISC-V processor](#3-the-risc-v-processor)
4. [SoC hardware: bus and peripherals](#4-soc-hardware-bus-and-peripherals)
5. [Software: toolchain, boot code and firmware](#5-software-toolchain-boot-code-and-firmware)
6. [Functional verification (RTL)](#6-functional-verification-rtl)
7. [Physical implementation of the CPU on SKY130](#7-physical-implementation-of-the-cpu-on-sky130)
8. [Custom standard cell in the RISC-V core](#8-custom-standard-cell-in-the-risc-v-core)
9. [Gate-level verification of the hardened chip](#9-gate-level-verification-of-the-hardened-chip)
10. [Results summary](#10-results-summary)
11. [Engineering challenges and how they were solved](#11-engineering-challenges-and-how-they-were-solved)
12. [Future work and project roadmap](#12-future-work-and-project-roadmap)
13. [Conclusion](#13-conclusion)
14. [References](#14-references)

---

## 1. Objectives

| # | Objective | Status |
|---|---|---|
| O1 | Define a RISC-V system: CPU, memory map, peripherals | ✅ rvsoc ([`riscv_soc/rtl/rvsoc.v`](riscv_soc/rtl/rvsoc.v)) |
| O2 | Write and compile bare-metal RISC-V software for it | ✅ C firmware, `-march=rv32i` |
| O3 | Verify that hardware and software work together | ✅ RTL simulation: all self-checks pass |
| O4 | Implement the RISC-V CPU physically on an open 130 nm PDK | ✅ GDSII, DRC 0, LVS clean |
| O5 | Design a custom standard cell and use it inside the CPU | ✅ `sky130_vsdinv`, 97 instances |
| O6 | Close timing and analyse the design (STA, CTS, SPEF) | ✅ typical corner met at 10 ns |
| O7 | Prove the *implemented* chip runs RISC-V code | ✅ gate-level simulation is identical to RTL |

## 2. System architecture

![rvsoc block diagram](images/riscv_soc/rvsoc_block_diagram.svg)

The SoC follows a classic microcontroller organisation. A single 32-bit RISC-V hart issues
loads, stores and instruction fetches on a **valid/ready memory bus**. A one-cycle **address
decoder** routes each transaction to RAM or to a memory-mapped peripheral using the top four address bits.

**Memory map**

| Region | Address | Access | Description |
|---|---|---|---|
| RAM | `0x0000_0000 – 0x0000_3FFF` | R/W/X | 16 KB code, data and stack (byte-enable writes) |
| UART | `0x1000_0000` | W: send byte · R: busy | 8N1 transmitter |
| | `0x1000_0004` | R/W | clock cycles per bit |
| GPIO | `0x2000_0000` | R/W | 8-bit output port (LEDs) |
| | `0x2000_0004` | R | 8-bit input port (switches) |
| TIMER | `0x3000_0000` | R | free-running 32-bit cycle counter |
| SIM_CTRL | `0x4000_0000` | W | test status register (simulation only) |

The CPU is connected by module name only. So the **same SoC RTL** is simulated with either the
picorv32 RTL or the **routed gate-level netlist of our hardened chip** (`-DGL`). This is what makes the
end-to-end check in §9 possible.

## 3. The RISC-V processor

The CPU is **picorv32** by Claire Wolf (ISC licence), a size-optimised RISC-V core that is widely
used in open-silicon projects. It was configured as follows (the defaults that were hardened):

| Parameter | Value | Meaning |
|---|---|---|
| ISA | **RV32I** | base integer ISA, 32 × 32-bit registers (`ENABLE_REGS_16_31=1`) |
| `ENABLE_COUNTERS(64)` | 1 | `rdcycle[h]` / `rdinstret[h]` |
| `ENABLE_REGS_DUALPORT` | 1 | two-read-port register file |
| `TWO_STAGE_SHIFT` | 1 | shifts in 4-bit then 1-bit steps (no barrel shifter, smaller area) |
| `CATCH_MISALIGN`, `CATCH_ILLINSN` | 1 | trap on misaligned access and illegal instruction |
| `ENABLE_MUL/DIV`, `COMPRESSED_ISA`, `ENABLE_IRQ` | 0 | M, C and interrupts not included (see §12) |
| `PROGADDR_RESET` | `0x0000_0000` | reset vector at the start of RAM |

picorv32 is a multi-cycle (non-pipelined) design. Average CPI is about 4, plus bus wait states, which
trades performance for a small, easily timed core. That suits a first silicon implementation.

## 4. SoC hardware: bus and peripherals

[`riscv_soc/rtl/rvsoc.v`](riscv_soc/rtl/rvsoc.v) (≈130 lines of Verilog):

- **Bus slave logic.** On `mem_valid` the decoder answers with `mem_ready` one cycle later. RAM writes
  respect `mem_wstrb`, so byte and halfword stores (`sb`, `sh`) work.
- **UART TX.** A 10-bit shift register (start, 8 data, stop) driven by a programmable
  baud divider. Software polls the busy bit before writing.
- **GPIO.** An output register drives 8 pins, and an input port is readable by software.
- **TIMER.** A free-running counter, used by the firmware to measure how long code takes.
- **SIM_CTRL.** Firmware writes its final verdict here, which lets the testbench end the simulation
  and grade it automatically.

## 5. Software: toolchain, boot code and firmware

| Item | Detail |
|---|---|
| Compiler | `riscv64-unknown-elf-gcc 13.2 -march=rv32i -mabi=ilp32 -O2 -nostdlib -ffreestanding` |
| Boot code | [`start.S`](riscv_soc/fw/start.S): sets `sp = 0x4000`, clears `.bss`, calls `main()`, writes the return value to `SIM_CTRL` |
| Linker script | [`link.ld`](riscv_soc/fw/link.ld): everything in the 16 KB RAM, entry `_start` at the reset vector |
| Image | `objcopy -O binary` → [`makehex.py`](riscv_soc/fw/makehex.py) → `firmware.hex` (32-bit words for `$readmemh`) |
| Size | **1,676 bytes** of code, 30 distinct RV32I opcodes ([`firmware.lst`](riscv_soc/results/firmware.lst)) |

[`main.c`](riscv_soc/fw/main.c) is a **self-checking** program that exercises the CPU and every peripheral:

| Test | What it exercises | Expected |
|---|---|---|
| GPIO walking-one, then read the switches | stores/loads to I/O, shifts | `gpio_in = 0xA5` |
| `fib(24)` | loops, add, branches | 46368 |
| `10!` with a shift-and-add `mul32()` | software multiply on an ISA with no `mul` | 3628800 |
| CRC-32 of `"RISC-V on Sky130"` | bit manipulation, xor, masks | `0x11fcdb8a` (matches Python's `zlib.crc32`) |
| Bubble sort of 12 signed integers, timed with TIMER | memory traffic, signed compare, stack arrays | sorted, cycles reported |
| Decimal printing with no divider | repeated subtraction of powers of ten | — |

## 6. Functional verification (RTL)

The testbench ([`tb_rvsoc.v`](riscv_soc/tb/tb_rvsoc.v)) acts as the outside world. It includes a
**real serial UART receiver** that samples the `uart_tx` pin in the middle of each bit and
prints the decoded characters. It also logs every GPIO change, drives the switch inputs to `0xA5`,
and stops on `SIM_CTRL`, a CPU trap or a timeout.

Console output of the RTL simulation ([`results/rtl_uart.log`](riscv_soc/results/rtl_uart.log)):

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
```

![rvsoc waveforms](images/riscv_soc/rvsoc_waveform.png)

*Top: UART activity over the whole run. Middle: the first three bytes on the wire. `0x0D` is sent
LSB-first as start, 1,0,1,1,0,0,0,0, stop. Bottom: GPIO walking-one, the switch echo `0xA5`, and the
final PASS pattern `0xFF`.*

## 7. Physical implementation of the CPU on SKY130

The CPU was implemented with **OpenLANE 1.0.2** on the **SkyWater SKY130A** PDK
(`sky130_fd_sc_hd` library). Each step is documented in detail, with logs, in the main
[README](README.md).

| Stage | Key result |
|---|---|
| Synthesis (Yosys + ABC, `DELAY 3` + sizing) | 9,553 cells, 1,596 flip-flops, 97 × `sky130_vsdinv` |
| Floorplan | 555.12 × 565.84 µm = **0.314 mm²**, 35.9 % utilisation, PDN on met4/met5 |
| Placement | global + detailed, timing-driven resizing |
| Clock tree synthesis | H-tree, **219 clock buffers**, 3–4 levels, skew 0.27 ns |
| Routing (TritonRoute) | **0 violations**, 653,245 µm of wire, 93,920 vias |
| Parasitic extraction | SPEF (OpenRCX), min/nom/max RC corners |
| Signoff STA, typical corner | setup slack **+3.64 ns**, hold **+0.29 ns** at a 10 ns (100 MHz) clock |
| Power / IR drop | 24.3 mW; worst VPWR drop ≈ 22 mV |
| Physical verification | Magic DRC **0**, LVS **clean** (10,968 nets), GDSII streamed |

| Final layout of the RISC-V CPU (KLayout) | Detail |
|---|---|
| ![routed](images/day5/routed.png) | ![routed zoom](images/day5/routed_zoom.png) |

**Timing exploration.** At an aggressive 5 ns clock, the default area-oriented synthesis gave
WNS −0.892 ns. A delay-oriented strategy brought it to −0.378 ns, and an ECO that upsized 27 cells
on critical paths closed it at **+0.316 ns**. The final build uses 10 ns, which leaves margin for
real clock-tree and wire delays.

## 8. Custom standard cell in the RISC-V core

The project goes beyond using a library: an inverter cell was **designed, characterised and
productised**, then used by the RISC-V core.

1. **Layout and extraction** in Magic, then a SPICE netlist with parasitics.
2. **Characterisation** in ngspice at 3.3 V with a 2 fF load: rise transition 57.3 ps,
   fall transition 27.0 ps, rise delay 60.1 ps, fall delay 27.8 ps.
3. **Library compliance.** Ports were checked against the routing-track grid, and the cell is
   3 × 0.46 µm wide by 2.72 µm high (the `unithd` site).
4. **LEF + liberty + GDS** were generated and added to the flow (`EXTRA_LEFS`, a merged `LIB_SYNTH`,
   `EXTRA_GDS_FILES`).
5. **Result:** ABC mapped **97 inverters of the RISC-V core** onto `sky130_vsdinv`. All 97 are placed,
   routed and streamed into the final GDSII, and pass DRC and LVS.

![sky130_vsdinv inside the routed RISC-V core](images/day4/vsdinv_in_layout.png)

## 9. Gate-level verification of the hardened chip

This is the result that turns a "core layout" into a **verified RISC-V system**. The same firmware
was run on the **post-route netlist written out by OpenLANE**
(`results/final/verilog/gl/picorv32.v`, 35,686 cell instances including the 97 custom inverters),
using the SKY130 standard-cell simulation models:

```bash
iverilog -DGL -DFUNCTIONAL -DUNIT_DELAY=#1 -DUSE_POWER_PINS \
    sky130_fd_sc_hd/verilog/primitives.v sky130_fd_sc_hd/verilog/sky130_fd_sc_hd.v \
    gl_cells.v  <routed picorv32 netlist>  rvsoc.v  tb_rvsoc.v
```

| | RTL simulation | Gate-level simulation of the routed chip |
|---|---|---|
| UART console | all checks `[OK]`, `RESULT: PASS` | **identical** |
| GPIO trace | 10 transitions | **identical (same cycle numbers)** |
| Total cycles | 73,436 | **73,436** |
| Simulation wall time | 1.6 s | 33 s |

[`riscv_soc/results/compare.txt`](riscv_soc/results/compare.txt):
`RTL and gate-level outputs are IDENTICAL (UART text, GPIO trace and cycle count)`

Synthesis, sizing, ECO, buffering, CTS, resizing, antenna diodes and the custom cell all
preserved the RISC-V behaviour of the design. This is the same kind of check that signoff teams use
(gate-level simulation) before tapeout.

## 10. Results summary

| Area | Metric | Value |
|---|---|---|
| ISA / CPU | RISC-V RV32I, picorv32 | 32 registers, counters, traps |
| System | Peripherals | RAM 16 KB, UART, GPIO, TIMER |
| Software | Firmware | C, 1,676 bytes, self-checking, PASS |
| Silicon | Process / library | SkyWater 130 nm / `sky130_fd_sc_hd` + custom cell |
| Silicon | Die area | 0.314 mm² |
| Silicon | Timing (typical) | 100 MHz met, +3.64 ns setup / +0.29 ns hold |
| Silicon | Power | 24.3 mW |
| Signoff | DRC / LVS / routing | 0 / clean / 0 violations |
| Proof | RTL vs gate-level firmware run | identical, 73,436 cycles |

**Known limitations, stated openly:**

- At the slow-slow corner (ss, 100 °C, 1.60 V) setup slack is −0.66 to −1.29 ns, so 100 MHz is a
  typical-corner result. A first estimate for all-corner closure is an ≈ 11.3 ns clock (~88 MHz),
  or corner-aware optimisation (§12).
- 36 nets have antenna-ratio warnings.
- The peripherals and RAM are verified in simulation; only the CPU was hardened.

## 11. Engineering challenges and how they were solved

| Challenge | Solution |
|---|---|
| The course material uses OpenLANE v0.x; the current release is 1.0.2 | Ported all steps: package version, PDN generated in the floorplan, new CTS defaults, scripted interactive runs |
| The custom cell was not used by synthesis when the libraries were given as a list (the resizer broke) | Merged the PDK liberty and the custom-cell liberty into one `LIB_SYNTH` file |
| GDS streaming failed because the custom cell was an abstract view | Exported the real layout (`sky130_vsdinv.gds`) and added it via `EXTRA_GDS_FILES` |
| Line-ending conversion corrupted the binary GDS on the Windows/WSL boundary | Normalised only the text file types; binaries are copied byte-for-byte |
| RV32I has no `mul`/`div`, so printing decimals needs division | Wrote a shift-and-add multiply and power-of-ten subtraction in firmware |
| Headless layout images on WSL | Magic plots through WSLg for DEF views; KLayout batch rendering for the final GDS |

## 12. Future work and project roadmap

The roadmap below builds on this project and lines up with the RISC-V programmes offered by
VSD (vlsisystemdesign.com):

| # | Next project | What it adds | Related VSD offering |
|---|---|---|---|
| 1 | **Harden the whole rvsoc**: CPU + peripherals + an OpenRAM SKY130 SRAM macro as one hierarchical design | A complete system on silicon, macro placement, hierarchical PnR | *VSDSquadron RTL-to-GDS programme* (Caravel management SoC, hierarchical RTL-to-GDS, gate-level simulation) |
| 2 | **Tape out** the design in a Caravel user-project wrapper | Pad ring, management SoC integration, real chips | *VSD community silicon tapeout* (student designs on SkyWater 130 nm) |
| 3 | **Pipelined RV32I core** in place of picorv32, then compare CPI, area and fmax | Micro-architecture, hazards, forwarding | *RISC-V based MYTH* workshop (single-cycle → pipelined RISC-V CPU, GCC, Spike, Verilator) |
| 4 | **ISA extensions**: enable M (`ENABLE_MUL/DIV`) and C (`COMPRESSED_ISA`), re-harden, measure area vs code size and speed | ISA/hardware trade-off study using this flow | MYTH / Hardware Design Program (RISC-V track) |
| 5 | **FPGA prototype** of rvsoc running the same firmware on hardware | Real UART/LED I/O, timing on FPGA | *VSDSquadron FM* RISC-V FPGA IP internship (iCE40UP5K) |
| 6 | **Port the firmware to a RISC-V microcontroller board** and compare against the SoC | Embedded drivers (GPIO, timer, UART) on real silicon | *VSDSquadron Mini* (CH32V003, RV32EC) and the RISC-V embedded firmware internship |
| 7 | **Edge-AI workload**, e.g. a small quantised classifier, on a RISC-V board | ML on RISC-V | *RISC-V Edge AI* internship (VSDSquadron Pro, FE310) |
| 8 | **Interrupts and a UART receiver** (`ENABLE_IRQ`, timer IRQ) for an interactive monitor | Event-driven firmware, CSR/IRQ handling | — |
| 9 | **All-corner timing closure** (ss/tt/ff) with multi-corner resizing | Production-grade signoff | — |
| 10 | **Mixed-signal SoC**: add an on-chip PLL for the clock and a DAC driven by GPIO | Analog/digital integration | VSD's open analog IPs (PLL, DAC) |

## 13. Conclusion

The project delivers a **RISC-V based system design** across the full stack:

- **ISA and software:** RV32I firmware built with the GNU toolchain.
- **System architecture:** a memory-mapped SoC with RAM, UART, GPIO and a timer.
- **Silicon implementation:** the RISC-V CPU hardened on the open SkyWater 130 nm process, including
  a custom-designed standard cell, with clean DRC/LVS and met timing at the typical corner.
- **Verification:** the post-route gate-level netlist of that chip runs the firmware
  **cycle-for-cycle identically** to the RTL.

Every result can be reproduced with open-source tools and the scripts in this repository.

## 14. References

1. RISC-V International, *The RISC-V Instruction Set Manual, Volume I: Unprivileged ISA*.
2. C. Wolf, *PicoRV32 — a size-optimized RISC-V CPU*, https://github.com/YosysHQ/picorv32
3. The OpenROAD Project, *OpenLane*, https://github.com/The-OpenROAD-Project/OpenLane
4. Google / SkyWater, *SKY130 open-source PDK*, https://github.com/google/skywater-pdk
5. N. Jose, *vsdstdcelldesign*, https://github.com/nickson-jose/vsdstdcelldesign
6. R. T. Edwards, *Magic VLSI* and the SKY130 DRC test suite, http://opencircuitdesign.com
7. VLSI System Design, *Digital VLSI SoC Design and Planning*, RISC-V MYTH, VSDSquadron programmes, https://www.vlsisystemdesign.com
