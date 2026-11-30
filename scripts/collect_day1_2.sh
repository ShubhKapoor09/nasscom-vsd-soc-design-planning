#!/usr/bin/env bash
# Copy Day 1/Day 2 reports from the OpenLane run into the repo and compute the key numbers.
# Usage: bash collect_day1_2.sh <repo_dir>
set -euo pipefail
R="$1"; RUN="$HOME/vsd/OpenLane/designs/picorv32a/runs/day1_2"
mkdir -p "$R/Day1" "$R/Day2"
cp "$RUN/reports/synthesis/1-synthesis.AREA_0.stat.rpt" "$R/Day1/synthesis_stat.rpt"
cp "$RUN/reports/floorplan/"*.rpt "$R/Day2/"
cp "$RUN/logs/floorplan/3-initial_fp.log" "$R/Day2/initial_fp.log"
grep -E "^(DESIGN|UNITS|DIEAREA|ROW .* 0 0 |COMPONENTS|PINS)" "$RUN/results/floorplan/picorv32.def" | head -8 > "$R/Day2/floorplan_def_header.txt"

STAT="$R/Day1/synthesis_stat.rpt"
CELLS=$(awk '/Number of cells:/{print $4; exit}' "$STAT")
DFFS=$(awk '/__df[a-z]*_[0-9]/{s+=$2} END{print s}' "$STAT")
python3 - "$CELLS" "$DFFS" "$RUN" > "$R/Day1/flop_ratio.txt" <<'EOF'
import sys
cells, dffs, run = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]
print(f"Total cells          : {cells}")
print(f"D flip-flops (dfxtp) : {dffs}")
print(f"Flop ratio           : {dffs}/{cells} = {dffs/cells:.4f} ({100*dffs/cells:.2f} %)")
EOF
cat "$R/Day1/flop_ratio.txt"

python3 - "$RUN" > "$R/Day2/die_area.txt" <<'EOF'
import sys, re
run = sys.argv[1]
d = open(f"{run}/results/floorplan/picorv32.def").read()
units = int(re.search(r"UNITS DISTANCE MICRONS (\d+)", d).group(1))
x1, y1, x2, y2 = map(int, re.search(r"DIEAREA \( (\d+) (\d+) \) \( (\d+) (\d+) \)", d).groups())
w, h = (x2 - x1) / units, (y2 - y1) / units
print(f"DEF units           : {units} per micron")
print(f"DIEAREA             : ({x1} {y1}) ({x2} {y2})")
print(f"Die width x height  : {w:.3f} um x {h:.3f} um")
print(f"Die area            : {w*h:.2f} um^2 = {w*h/1e6:.4f} mm^2")
core = open(f"{run}/reports/floorplan/3-initial_fp_core_area.rpt").read().split()
cx1, cy1, cx2, cy2 = map(float, core[:4])
print(f"Core area           : {(cx2-cx1):.2f} um x {(cy2-cy1):.2f} um = {(cx2-cx1)*(cy2-cy1):.2f} um^2")
EOF
cat "$R/Day2/die_area.txt"
