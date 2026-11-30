#!/usr/bin/env bash
# Day 3: extract, simulate and render the sky130_inv custom inverter.
# Usage: bash day3_inverter.sh <repo_dir> <work_dir>
set -euo pipefail
R="$1"; W="$2"
mkdir -p "$W" "$R/images/day3" "$R/Day3"
cd "$W"
cp "$R/Day3/sky130_inv_tran.spice" . && sed -i 's/\r$//' sky130_inv_tran.spice

# 1. Extract the netlist from layout
magic -dnull -noconsole -T sky130A.tech sky130_inv.mag <<'EOF' > magic_extract.log 2>&1
extract all
ext2spice cthresh 0 rthresh 0
ext2spice
quit -noprompt
EOF
cp sky130_inv.spice "$R/Day3/sky130_inv_extracted.spice"

# 2. Transient simulation + measurements
ngspice -b sky130_inv_tran.spice > ngspice.log 2>&1
grep -E '^(rise|fall|cell)_' ngspice.log | tee "$R/Day3/inv_measurements.txt"
python3 "$R/scripts/plot_tran.py" sky130_inv_tran.dat "$R/images/day3/inv_transient.png"

# 3. Layout picture
magic -dnull -noconsole -T sky130A.tech sky130_inv.mag <<'EOF' > magic_plot.log 2>&1
select top cell
plot pnm inv 1200
quit -noprompt
EOF
tail -3 magic_plot.log
convert inv.pnm "$R/images/day3/inv_layout_magic.png"
ls -la "$R/images/day3"
