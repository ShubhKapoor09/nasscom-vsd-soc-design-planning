# RISC-V Based System Design — from C firmware to a SKY130 GDSII

**Project report: [PROJECT_REPORT.md](PROJECT_REPORT.md) · [PDF](PROJECT_REPORT.pdf)**

This repository is a complete **RISC-V based system design** built in the **NASSCOM–VSD "Digital VLSI
SoC Design and Planning"** programme:

- **System:** *rvsoc*, an RV32I **picorv32** CPU with 16 KB RAM, UART, GPIO and a timer
  ([`riscv_soc/`](riscv_soc)), running **bare-metal C firmware** built with the RISC-V GNU toolchain.
- **Silicon:** the RISC-V CPU is taken from RTL to a **DRC-clean, LVS-clean GDSII** with
  **OpenLANE** on the **SkyWater 130 nm (Sky130)** PDK (0.314 mm², 100 MHz at the typical corner).
  It includes a **custom inverter standard cell** (`sky130_vsdinv`) that was designed, characterised and
  used 97 times in the core.
- **Proof:** the firmware runs on the **post-route gate-level netlist of the chip** with UART output,
  GPIO trace and cycle count (73,436) **identical** to the RTL.

| rvsoc architecture | Final RISC-V CPU layout |
|---|---|
| ![rvsoc](images/riscv_soc/rvsoc_block_diagram.svg) | ![layout](images/day5/routed.png) |

All work was run locally on **WSL2 Ubuntu 24.04** with open-source tools. Every number here comes
from the logs and reports in this repository, and every step can be re-run with the scripts in
[`scripts/`](scripts) and [`riscv_soc/`](riscv_soc). The sections below document the physical-design
labs day by day. The [RISC-V system](#risc-v-system-rvsoc--firmware-and-gate-level-verification)
section covers the SoC and firmware.

## Results at a glance

| Day | Task | Result |
|---|---|---|
| 1 | Synthesis of picorv32a, flop ratio | **1596 DFFs / 9442 cells = 0.1690 (16.90 %)** |
| 2 | Floorplan (util 35 %, AR 1) | Die **546.795 µm × 557.515 µm = 0.3048 mm²** |
| 2 | Placement | Global + detailed placement legal, rendered below |
| 3 | `sky130_inv` characterisation (ngspice) | Rise tr **57.3 ps**, fall tr **27.0 ps**, rise delay **60.1 ps**, fall delay **27.8 ps** |
| 3 | Sky130 DRC lab (Magic) | Added missing **poly.9** (3 new hits) and **nwell.4** (10 new hits) rules |
| 4 | Custom cell → LEF, used in synthesis | `sky130_vsdinv` instantiated **74×** (AREA 0) / **97×** (DELAY 3) |
| 4 | Pre-layout STA @ 5 ns | WNS **−0.892 → −0.378 ns** (strategy) **→ +0.316 ns** (ECO, 27 upsizes) |
| 4 | CTS (H-tree, 219 clock buffers) + post-CTS STA @ 10 ns | Setup slack **+4.52 ns**, hold slack **+0.21 ns**, skew **0.27 ns** |
| 5 | Routing (TritonRoute) | **0 DRC violations**, 653,245 µm of wire, 93,920 vias |
| 5 | SPEF + post-route STA (typical) | Setup **+3.64 ns**, hold **+0.29 ns**, critical path **4.11 ns** |
| 5 | Signoff | Magic DRC **0**, LVS **clean** (10,968 nets), GDSII ✅, antenna: 36 nets flagged |
| SoC | C firmware on rvsoc, RTL simulation | All self-checks **PASS** (73,436 cycles) |
| SoC | Same firmware on the **routed gate-level netlist** | **Identical** to RTL: UART, GPIO, cycle count |

## Contents

- [Environment](#environment)
- [Repository layout](#repository-layout)
- [How to reproduce](#how-to-reproduce)
- [Day 1 — Inception of open-source EDA, OpenLANE and Sky130 PDK](#day-1--inception-of-open-source-eda-openlane-and-sky130-pdk)
- [Day 2 — Good floorplan vs bad floorplan and introduction to library cells](#day-2--good-floorplan-vs-bad-floorplan-and-introduction-to-library-cells)
- [Day 3 — Design library cell using Magic layout and ngspice characterisation](#day-3--design-library-cell-using-magic-layout-and-ngspice-characterisation)
- [Day 4 — Pre-layout timing analysis and clock tree synthesis](#day-4--pre-layout-timing-analysis-and-clock-tree-synthesis)
- [Day 5 — RTL to GDSII: power distribution network and routing](#day-5--rtl-to-gdsii-power-distribution-network-and-routing)
- [RISC-V system (rvsoc) — firmware and gate-level verification](#risc-v-system-rvsoc--firmware-and-gate-level-verification)
- [Differences from the course VM](#differences-from-the-course-vm)
- [Acknowledgements](#acknowledgements)

## Environment

| Item | Version |
|---|---|
| Host | Windows 11 + WSL2, Ubuntu 24.04 LTS |
| OpenLANE | 1.0.2 (`The-OpenROAD-Project/OpenLane` @ `ff5509f`, Docker image) |
| PDK | Sky130A via `ciel`, open_pdks `0fe599b` |
| Tools in the image | Yosys, ABC, OpenROAD, OpenSTA 2.4.0, Magic, Netgen, KLayout |
| Local tools | Magic 8.3.105, ngspice, Python 3 + matplotlib |
| Custom cell source | [nickson-jose/vsdstdcelldesign](https://github.com/nickson-jose/vsdstdcelldesign) |
| DRC lab files | `drc_tests.tgz` from opencircuitdesign.com (R. Timothy Edwards) |

## Repository layout

```
.
├── README.md
├── PROJECT_REPORT.md         # "RISC-V Based System Design" project report
├── riscv_soc/                # rvsoc: RTL, firmware, testbench, RTL + gate-level simulation results
├── designs/picorv32a/        # OpenLANE design: config.tcl, config_day4_5.tcl, run scripts, SDC, custom cell LEF/lib
├── Day1/                     # synthesis statistics, flop ratio
├── Day2/                     # floorplan reports, die/core area
├── Day3/                     # inverter SPICE decks + measurements, DRC lab results and tech-file fix
├── Day4/                     # sky130_vsdinv LEF/lib/mag, STA + ECO reports, CTS reports
├── Day5/                     # routing / SPEF / signoff reports, final GDS
├── images/                   # layouts and plots used in this README
└── scripts/                  # everything used to run and post-process the labs
```

## How to reproduce

```bash
# 1. system packages (Docker, Magic, ngspice, gh ...) — needs sudo once
bash scripts/wsl_setup.sh

# 2. OpenLANE + Sky130 PDK
mkdir -p ~/vsd && cd ~/vsd
git clone --depth 1 https://github.com/The-OpenROAD-Project/OpenLane.git
cd OpenLane && git submodule update --init --depth 1 designs/ci && make pull-openlane && make pdk
cd ~/vsd && git clone --depth 1 https://github.com/nickson-jose/vsdstdcelldesign.git
wget http://opencircuitdesign.com/open_pdks/archive/drc_tests.tgz && tar xfz drc_tests.tgz

# 3. labs (REPO = path of this repository)
bash scripts/setup_design.sh $REPO                         # copy design into OpenLane/designs/picorv32a
bash scripts/ol_run.sh designs/picorv32a/run_day1_2.tcl    # Day 1 + 2
bash scripts/collect_day1_2.sh $REPO
bash scripts/day3_inverter.sh $REPO ~/vsd/day3             # Day 3 inverter
bash scripts/day3_drc.sh $REPO                             # Day 3 DRC lab
bash scripts/day4_cell.sh $REPO                            # Day 4 custom cell LEF/lib
bash scripts/setup_design.sh $REPO
bash scripts/ol_run.sh designs/picorv32a/run_day4_synth.tcl
bash scripts/day4_sta.sh $REPO 5.0                         # Day 4 STA + ECO
bash scripts/run_full_flow.sh final                        # Day 4 + 5 full flow (tag "final")
bash scripts/collect_day4_5.sh $REPO final
bash scripts/render_gds.sh <run_dir> images/day5/routed.png
```

Layout pictures are rendered headlessly: floorplan, placement and CTS DEFs with Magic
(`scripts/render_def.sh`, WSLg X server), and the final GDSII with KLayout (`scripts/render_gds.sh`).

---

## Day 1 — Inception of open-source EDA, OpenLANE and Sky130 PDK

### Theory in brief

- **Package, chip, core, pads.** A packaged IC contains a die. The die has a ring of I/O pads around the
  **core**, where all the digital logic lives. An SoC core combines a CPU (here RISC-V), memories,
  and analogue/foundry IPs such as PLLs, ADCs and SRAM macros.
- **From software to hardware.** An application is compiled to the ISA (RISC-V assembly → machine
  code). The ISA is implemented in RTL (Verilog). The RTL is synthesised into a gate-level netlist,
  which physical design turns into a layout (GDSII) that the foundry fabricates.
- **Open-source ASIC design** needs three things: RTL designs (picorv32), EDA tools (Yosys, OpenROAD,
  Magic …) and a PDK. **Sky130** was the first manufacturable open-source PDK, released by
  Google and SkyWater.
- **The OpenLANE flow** automates RTL → GDSII: synthesis (Yosys + ABC) → STA (OpenSTA) →
  floorplan and PDN → placement → CTS (TritonCTS) → global and detailed routing (FastRoute /
  TritonRoute) → RC extraction (SPEF) → signoff STA → GDS streaming (Magic / KLayout) → DRC, LVS and
  antenna checks.

### Lab — synthesis and flop ratio

```tcl
# designs/picorv32a/run_day1_2.tcl  (run with scripts/ol_run.sh)
package require openlane
prep -design picorv32a -tag day1_2 -overwrite
run_synthesis
```

Cell statistics from [`Day1/synthesis_stat.rpt`](Day1/synthesis_stat.rpt):

```
Number of cells:               9442
  sky130_fd_sc_hd__dfxtp_2     1596
Chip area for module '\picorv32': 100462.601600
```

**Flop ratio = number of D flip-flops ÷ total number of cells = 1596 ÷ 9442 = 0.1690 → 16.90 %**
([`Day1/flop_ratio.txt`](Day1/flop_ratio.txt))

---

## Day 2 — Good floorplan vs bad floorplan and introduction to library cells

### Theory in brief

- **Utilisation factor** = area occupied by the netlist ÷ total core area. **Aspect ratio** = core
  height ÷ core width. Practical utilisation is typically 50–70 %, which leaves room for buffers,
  CTS and routing. This lab uses 35 %.
- **Pre-placed cells** (macros and IPs) are fixed before automatic placement. **Decoupling
  capacitors** placed around them supply transient current locally, which limits the IR drop and
  noise caused by long supply wires.
- **Power planning** uses a mesh of VDD/VSS straps instead of a single supply point. This reduces
  ground bounce and voltage droop when many cells switch at once.
- **Pin placement** follows the connectivity of the logic. Clock pins are kept wide and low-resistance.
  A **logical cell placement blockage** stops cells being placed in the I/O ring.
- **Placement** first legalises cells into rows (global → detailed placement). Long or slow nets
  are then fixed by repeater insertion, and the result is checked again with STA using estimated wire loads.
- **Library cell design flow:** inputs (PDK, DRC/LVS rules, SPICE models, specs) → design steps
  (circuit design, layout, characterisation) → outputs (CDL, GDSII, LEF, extracted SPICE, timing,
  noise and power `.lib`).
- **Timing characterisation** uses thresholds: `slew_low/high_rise/fall_thr` (20 % / 80 %) and
  `in/out_rise/fall_thr` (50 %). The **propagation delay** is out(50 %) − in(50 %), and the
  **transition time** is the 20 %→80 % (or 80 %→20 %) time.

### Lab — floorplan

```tcl
run_floorplan
```

Key settings in [`designs/picorv32a/config.tcl`](designs/picorv32a/config.tcl):
`FP_CORE_UTIL 35`, `PL_TARGET_DENSITY 0.55`, `FP_IO_MODE 1` (random equidistant pins).

From the floorplan DEF ([`Day2/die_area.txt`](Day2/die_area.txt)):

```
UNITS DISTANCE MICRONS 1000 ;
DIEAREA ( 0 0 ) ( 546795 557515 ) ;
Die width x height  : 546.795 um x 557.515 um
Die area            : 304846.41 um^2 = 0.3048 mm^2
Core area           : 535.44 um x 533.12 um = 285453.77 um^2
```

| Floorplan (rows, tap cells, PDN straps, I/O pins) |
|---|
| ![floorplan](images/day2/floorplan.png) |

### Lab — placement

```tcl
run_placement     ;# global placement → resizer → detailed placement
```

| Placement |
|---|
| ![placement](images/day2/placement.png) |

---

## Day 3 — Design library cell using Magic layout and ngspice characterisation

### Theory in brief

- **CMOS inverter VTC.** The switching threshold **Vm** is the point where Vin = Vout and both
  transistors are in saturation. It depends on the pull-up/pull-down strength ratio (Wp/Lp ÷ Wn/Ln).
  Making the PMOS about 2–3× wider balances rise and fall delays.
- **16-mask CMOS process:** substrate selection → active region (LOCOS/STI) → N-well and P-well →
  gate (poly) → LDD → source/drain → contacts and local interconnect → multi-level metal → passivation.
- **Layout → extraction → SPICE.** Magic extracts devices and parasitics from the layout
  (`extract all`, `ext2spice`). The netlist is then simulated in ngspice to characterise the cell.

### Lab — inverter layout, extraction and transient simulation

The inverter layout comes from [vsdstdcelldesign](https://github.com/nickson-jose/vsdstdcelldesign).

```tcl
# Magic (scripts/day3_inverter.sh)
extract all
ext2spice cthresh 0 rthresh 0
ext2spice
```

| `sky130_inv` layout in Magic |
|---|
| ![inverter layout](images/day3/inv_layout_magic.png) |

The extracted netlist is in [`Day3/sky130_inv_extracted.spice`](Day3/sky130_inv_extracted.spice).
The simulation deck [`Day3/sky130_inv_tran.spice`](Day3/sky130_inv_tran.spice) makes the course edits:
`.option scale=0.01u` (the Magic grid is 0.01 µm), `pshort_model.0` / `nshort_model.0`, a 3.3 V supply,
a pulse input and a 2 fF load. It also adds `.measure` statements so ngspice computes the numbers directly:

![inverter transient](images/day3/inv_transient.png)

| Parameter | Definition | Value |
|---|---|---|
| Rise transition | Y: 20 % → 80 % of VDD | **57.31 ps** |
| Fall transition | Y: 80 % → 20 % of VDD | **27.05 ps** |
| Cell rise delay | A falling 50 % → Y rising 50 % | **60.09 ps** |
| Cell fall delay | A rising 50 % → Y falling 50 % | **27.77 ps** |

([`Day3/inv_measurements.txt`](Day3/inv_measurements.txt))

### Lab — Sky130 DRC rules in Magic (`drc_tests`)

`drc_tests` contains one small layout per rule group. In the lab, Magic's
`sky130A.tech` file has some rules that are **missing or incomplete**, and the exercise is to find
and fix them. I patched the tech file ([`scripts/patch_tech.py`](scripts/patch_tech.py),
diff in [`Day3/drc/sky130A_tech_fix.diff`](Day3/drc/sky130A_tech_fix.diff)):

1. **poly.9.** A poly resistor must be ≥ 0.48 µm from poly *and* diffusion. The original file only
   checked `npres` → N-tap and `xhrpoly/uhrpoly` → diffusion. I added:
   ```
   spacing npres allpolynonres 480 touching_illegal "poly.resistor spacing to poly < %d (poly.9)"
   spacing npres alldiff       480 touching_illegal "poly.resistor spacing to diffusion < %d (poly.9)"
   spacing xhrpoly,uhrpoly,xpc allpolynonres 480 touching_illegal "xhrpoly/uhrpoly resistor spacing to poly < %d (poly.9)"
   ```
2. **nwell.4.** Every N-well must contain an N-tap. This needs a derived (CIF) layer, so the check is
   only enabled in the `drc(full)` style:
   ```
   templayer nwell_tapped
    bloat-all nsc nwell
   templayer nwell_untapped nwell
    and-not nwell_tapped
   ...
   variants (full)
    cifmaxwidth nwell_untapped 0 bend_illegal "Nwell missing tap (nwell.4)"
   ```

Results with `drc style drc(full); drc check` ([`Day3/drc/`](Day3/drc)):

| Test cell | Rule types flagged before fix | After fix | Newly detected errors |
|---|---|---|---|
| `poly.mag`  | 15 | 17 | **poly.9** resistor→poly: 1, **poly.9** xhrpoly/uhrpoly→poly: 2 |
| `nwell.mag` |  4 |  5 | **nwell.4** "Nwell missing tap": 10 |

| poly.mag | nwell.mag |
|---|---|
| ![poly](images/day3/drc_poly.png) | ![nwell](images/day3/drc_nwell.png) |

---

## Day 4 — Pre-layout timing analysis and clock tree synthesis

### Theory in brief

- **Standard-cell rules for the PnR tools.** Input and output ports must lie on the intersections of
  the routing tracks (`tracks.info`). The cell width must be an odd multiple of the horizontal track
  pitch, and the cell height a multiple of the vertical track pitch (the `unithd` site is 0.46 × 2.72 µm).
- **Delay tables.** NLDM `.lib` tables index delay and output slew by input transition and output
  load. STA interpolates between table entries.
- **Setup and hold.** Setup requires data arrival ≤ T_clk − t_setup − uncertainty (+ skew).
  Hold requires data arrival ≥ t_hold + skew. Clock jitter is modelled as uncertainty.
- **CTS** builds a balanced buffer tree (H-tree style) to minimise skew. Clock nets are
  shielded and routed first to avoid crosstalk. Post-CTS STA uses the real clock latencies
  instead of an ideal clock.

### Lab — grid check, LEF extraction, plugging the cell into the flow

The li1 tracks of `sky130_fd_sc_hd` (from `tracks.info`) are X pitch 0.46 µm at offset 0.23 µm, and
Y pitch 0.34 µm at offset 0.17 µm. In Magic: `grid 0.46um 0.34um 0.23um 0.17um`.

| Check | Value | OK |
|---|---|---|
| Port **A** (li1) covers a track crossing | box x 0.10–0.45, y 1.21–1.64 ⊃ (0.23, 1.53) | ✅ |
| Port **Y** (li1) covers a track crossing | box x 0.96–1.31, y 1.21–1.64 ⊃ (1.15, 1.53) | ✅ |
| Width is an odd multiple of the X pitch | 1.38 = 3 × 0.46 | ✅ |
| Height is a multiple of the Y pitch | 2.72 = 8 × 0.34 | ✅ |

The ports were already defined in the `.mag`: A input, Y output, VPWR power, VGND ground. The cell
is saved as `sky130_vsdinv` and the LEF is written:

```tcl
save sky130_vsdinv.mag
lef write sky130_vsdinv.lef
```

→ [`Day4/sky130_vsdinv.lef`](Day4/sky130_vsdinv.lef) (`SIZE 1.380 BY 2.720 ; SITE unithd ;`).
The timing view of the cell (`sky130_vsdinv` from the vsdstdcelldesign libs) is extracted into
[`Day4/sky130_vsdinv.lib`](Day4/sky130_vsdinv.lib).
Both files are added to the design through [`config.tcl`](designs/picorv32a/config.tcl):

```tcl
set ::env(EXTRA_LEFS) [glob $::env(DESIGN_DIR)/src/*.lef]
set ::env(EXTRA_LIBS) "$::env(DESIGN_DIR)/src/sky130_vsdinv.lib"
set ::env(LIB_SYNTH)  [list <sky130_fd_sc_hd__tt_025C_1v80.lib> $::env(DESIGN_DIR)/src/sky130_vsdinv.lib]
```

ABC now maps inverters onto the custom cell:

| Synthesis strategy | Cells | `sky130_vsdinv` instances | Chip area (µm²) |
|---|---|---|---|
| `AREA 0` (default) | 9442 | **74** | 100560.2 |
| `DELAY 3` + `SYNTH_SIZING 1` | 9553 | **97** | 103613.1 |

### Lab — pre-layout STA and timing fix (OpenSTA)

Both netlists were analysed in OpenSTA at a tight **5 ns clock**
([`scripts/sta_eco.tcl`](scripts/sta_eco.tcl), constraints in
[`my_base.sdc`](designs/picorv32a/src/my_base.sdc): IO delay 20 % of the period, `inv_8` input drive,
17.65 fF output load, 0.25 ns clock uncertainty).

The worst path then gets a **manual-style ECO**, as done with `replace_cell` in the course: each
cell on the current worst setup path is upsized (`_2 → _4 → _8`), and the swap is kept only if
WNS improves. This is repeated until no swap helps. The netlist is then written back with
`write_verilog`.

| Step | WNS (ns) | TNS (ns) |
|---|---|---|
| `AREA 0` | **−0.8920** | −64.0065 |
| `DELAY 3` + sizing | **−0.3780** | −1.9491 |
| `DELAY 3` + ECO (27 upsizes) | **+0.3156** ✅ | 0.0000 |

First swaps from the ECO log ([`Day4/sta/d4_delay3_summary.txt`](Day4/sta/d4_delay3_summary.txt)):

```
ECO   _13063_    sky130_fd_sc_hd__buf_2 -> sky130_fd_sc_hd__buf_4     WNS -0.3780 -> -0.3285
ECO   _13031_    sky130_fd_sc_hd__nor4_2 -> sky130_fd_sc_hd__nor4_4   WNS -0.3112 -> -0.1289
ECO   _12957_    sky130_fd_sc_hd__nor4_2 -> sky130_fd_sc_hd__nor4_4   WNS -0.0657 -> 0.0657
...
RESULT after_eco    WNS=0.3156 ns  TNS=0.0000 ns
```

Full path reports: [`Day4/sta/`](Day4/sta).

### Lab — full flow with the custom cell, CTS and post-CTS STA

The whole flow is then run with the custom cell and the Day 4 timing settings
([`config_day4_5.tcl`](designs/picorv32a/config_day4_5.tcl): `SYNTH_STRATEGY "DELAY 3"`,
`SYNTH_SIZING 1`, `CLOCK_PERIOD 10.0`). The 10 ns clock leaves margin for the real clock tree and wire
parasitics, which the 5 ns pre-layout experiment does not include.

```bash
bash scripts/run_full_flow.sh final     # ./flow.tcl -design picorv32a -config_file .../config_day4_5.tcl -tag final
```

After placement the floorplan is 555.12 × 565.84 µm (0.3141 mm², 35.85 % utilisation). All **97**
`sky130_vsdinv` instances are placed and routed, with the Day 3 layout streamed into the final GDSII through
`EXTRA_GDS_FILES`.

**Clock tree synthesis** (TritonCTS, [`Day4/cts/cts_summary.txt`](Day4/cts/cts_summary.txt)):

```
TritonCTS found 1 clock nets.
Generating H-Tree topology for net clk.
Created 219 clock buffers.  (root: clkbuf_16, tree: clkbuf_8/4/2)
Minimum number of buffers in the clock path: 3.
Maximum number of buffers in the clock path: 4.
```

**Post-CTS STA** (OpenROAD, typical corner, real propagated clock)
([`Day4/cts/16-cts_sta.summary.rpt`](Day4/cts/16-cts_sta.summary.rpt)):

| Metric | Value |
|---|---|
| WNS / TNS | 0.00 / 0.00 |
| Worst setup slack | **+4.52 ns** |
| Worst hold slack | **+0.21 ns** |
| Clock skew | **0.27 ns** (latency 0.80 ns vs 0.54 ns) |

`CTS_CLK_BUFFER_LIST` in the current Sky130 config is already `clkbuf_8 clkbuf_4 clkbuf_2`. That means
the course's "remove `clkbuf_1` from the list and re-run CTS" improvement is already the default.

| After CTS |
|---|
| ![cts](images/day4/cts.png) |

| `sky130_vsdinv` instance `_07761_` inside the final routed layout (outlined cell in the centre, KLayout) |
|---|
| ![vsdinv in layout](images/day4/vsdinv_in_layout.png) |

---

## Day 5 — RTL to GDSII: power distribution network and routing

### Theory in brief

- **Power distribution network.** VDD/VSS rings around the core feed vertical and horizontal straps
  (met4/met5). The standard-cell rows pick up power from met1 rails, which connect to the straps
  through via stacks.
- **Maze routing (Lee's algorithm).** The router expands a wave from source to target over a routing grid
  and back-traces the shortest path. Real routers split this into **global routing** (coarse
  routing guides) and **detailed routing** (exact tracks, vias and DRC-correct shapes).
- **Routing DRC** covers wire width, wire spacing, via width and spacing, and minimum area. Shorts and
  opens are fixed by moving wires to another layer.
- **Parasitic extraction (SPEF).** Real R and C of every routed net are extracted and back-annotated
  for signoff STA across process and RC corners.

### Lab — PDN, routing, SPEF, signoff

In OpenLANE 1.0.2 the PDN is built at the end of `run_floorplan` (the course runs `gen_pdn` separately).
The full run then continues with:

```
run_cts → run_routing (global: FastRoute, detailed: TritonRoute) → run_parasitics_sta (OpenRCX SPEF + STA)
→ run_magic (GDSII) → run_klayout → run_magic_spice_export → run_lvs → run_magic_drc → run_antenna_check
```

**Detailed routing** ([`Day5/routing/detailed_routing_summary.txt`](Day5/routing/detailed_routing_summary.txt)):

```
Completing 100% with 0 violations.
Total wire length = 653245 um.
Total number of vias = 93920.
```

| Final routed GDSII (KLayout) | Zoom, centre of the die |
|---|---|
| ![routed](images/day5/routed.png) | ![routed zoom](images/day5/routed_zoom.png) |

**Post-route STA with extracted SPEF** ([`Day5/signoff/`](Day5/signoff)):

| Analysis | Setup worst slack | Hold worst slack | Skew |
|---|---|---|---|
| Typical corner (tt 25 °C 1.8 V, nominal RC) | **+3.64 ns** | **+0.29 ns** | 0.35 ns |
| Multi-corner, min RC (worst over ss/tt/ff libs) | −0.66 ns | +0.09 ns | — |
| Multi-corner, nom RC | −0.94 ns | +0.09 ns | — |
| Multi-corner, max RC | −1.29 ns | +0.09 ns | — |

At the typical corner the design closes timing at 10 ns (critical path 4.11 ns, no slew, cap or
fanout violations). The negative numbers in the multi-corner rows come from the **slow-slow
(ss, 100 °C, 1.60 V)** library corner. Closing that corner too would need a ~11.3 ns clock or more
corner-aware optimisation (`RSZ_` / `GLB_RESIZER_` timing repair at the slowest corner). The course
only targets the typical corner, so this is left as an observation.

**Power and IR drop** (typical corner):

| Metric | Value |
|---|---|
| Total power | 24.3 mW (internal 14.5 mW, switching 9.81 mW, leakage 71.5 nW) |
| Worst VPWR drop | 1.800 → 1.778 V (≈ 22 mV) |
| Worst VGND bounce | 21.4 mV |

**SPEF / final views** ([`Day5/final/`](Day5/final), gzip-compressed):
`picorv32.spef.gz`, `picorv32.def.gz`, `picorv32.gds.gz`, `picorv32.gl.v.gz`

**Physical signoff** ([`Day5/manufacturability.rpt`](Day5/manufacturability.rpt)):

```
Magic DRC Summary:   Total Magic DRC violations is 0
LVS Summary:         Number of nets: 10968 | Number of nets: 10968
                     Design is LVS clean.
Antenna Summary:     Pin violations: 50   Net violations: 36
```

The antenna report ([`Day5/signoff/43-antenna_violators.rpt`](Day5/signoff/43-antenna_violators.rpt))
lists long met1/met3 nets whose partial-to-required ratio is above 1 (worst 3.31×). OpenLANE's default
diode-insertion strategy did not remove all of them. They could be fixed with
`DIODE_ON_PORTS`/`GRT_REPAIR_ANTENNAS` iterations or by forcing a layer hop on the long nets.

---

## RISC-V system (rvsoc) — firmware and gate-level verification

The hardened picorv32 is the CPU of a small SoC ([`riscv_soc/rtl/rvsoc.v`](riscv_soc/rtl/rvsoc.v)):

| Address | Block |
|---|---|
| `0x0000_0000` | 16 KB RAM (code, data, stack) |
| `0x1000_0000` | UART TX, 8N1, programmable divider |
| `0x2000_0000` | GPIO: 8 outputs, 8 inputs |
| `0x3000_0000` | 32-bit timer |
| `0x4000_0000` | SIM_CTRL (test status) |

Firmware ([`riscv_soc/fw/main.c`](riscv_soc/fw/main.c)) is compiled with
`riscv64-unknown-elf-gcc -march=rv32i -mabi=ilp32 -O2 -nostdlib` (1,676 bytes). It runs self-checking
tests: GPIO, Fibonacci, a software-multiply factorial, CRC-32, and a sort timed with the hardware timer.
The testbench decodes the real serial `uart_tx` line:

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

The same SoC was then simulated with the CPU replaced by the **post-route gate-level netlist from
the `final` OpenLANE run** (35,686 SKY130 cell instances, including the 97 `sky130_vsdinv`). Result
([`riscv_soc/results/compare.txt`](riscv_soc/results/compare.txt)):

```
RTL and gate-level outputs are IDENTICAL (UART text, GPIO trace and cycle count)
```

```bash
bash scripts/wsl_setup_riscv.sh   # RISC-V GCC + Icarus Verilog (root)
bash riscv_soc/run.sh all         # firmware -> RTL sim -> gate-level sim -> compare
```

---

## Differences from the course VM

The course videos use a 2020 OpenLANE (v0.x). This repo uses the current OpenLANE 1.0.2, so a few
commands differ:

| Course (OpenLANE v0.x) | Here (OpenLANE 1.0.2) |
|---|---|
| `package require openlane 0.9` | `package require openlane` (the package is 1.0.2) |
| `./flow.tcl -interactive`, then type the commands | the same commands are stored in `designs/picorv32a/run_*.tcl` and run with `-interactive -file` |
| `set ::env(LIB_SYNTH) <lib with vsdinv>` | `LIB_SYNTH` is a list (PDK tt lib + `sky130_vsdinv.lib`), which OpenLANE merges and trims |
| `gen_pdn` is run separately after CTS | the PDN is generated during `run_floorplan` |
| removing `clkbuf_1` from `CTS_CLK_BUFFER_LIST` | the PDK default list is already `clkbuf_8 clkbuf_4 clkbuf_2` |
| `run_routing` + `run_magic_spice_export` / SPEF scripts | `run_routing` → `run_parasitics_sta` (OpenRCX SPEF + multi-corner STA) |
| design module `picorv32a` | the CI copy of the RTL names the top module `picorv32` (`DESIGN_NAME picorv32`) |

## Acknowledgements

- [Kunal Ghosh](https://github.com/kunalg123) and the VSD team, for the workshop
- [Nickson Jose](https://github.com/nickson-jose/vsdstdcelldesign), for the inverter cell
- [R. Timothy Edwards](http://opencircuitdesign.com), for Magic and the Sky130 DRC lab
- [The OpenROAD Project / OpenLANE](https://github.com/The-OpenROAD-Project/OpenLane), the
  [SkyWater PDK](https://github.com/google/skywater-pdk) and NASSCOM FutureSkills Prime
