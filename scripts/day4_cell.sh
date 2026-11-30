#!/usr/bin/env bash
# Day 4: turn the sky130_inv layout into the sky130_vsdinv standard cell (LEF + liberty)
# and copy it into the picorv32a design.
# Usage: bash day4_cell.sh <repo_dir>
set -euo pipefail
R="$1"; W="$HOME/vsd/day4"; V="$HOME/vsd/vsdstdcelldesign"
mkdir -p "$W" "$R/Day4" "$R/designs/picorv32a/src"
cd "$W"
cp "$V/sky130_inv.mag" "$V/libs/sky130A.tech" .

magic -dnull -noconsole -T sky130A.tech sky130_inv.mag <<'EOF' > magic_lef.log 2>&1
# li1 routing tracks of sky130_fd_sc_hd (tracks.info): X 0.23 0.46, Y 0.17 0.34
grid 0.46um 0.34um 0.23um 0.17um
save sky130_vsdinv.mag
load sky130_vsdinv
lef write sky130_vsdinv.lef
gds write sky130_vsdinv.gds
quit -noprompt
EOF
tail -3 magic_lef.log
python3 "$R/scripts/extract_lib_cell.py" "$V/libs/sky130_fd_sc_hd__typical.lib" sky130_vsdinv \
  sky130_vsdinv.lib sky130_vsdinv_tt_025C_1v80

cp sky130_vsdinv.mag sky130_vsdinv.lef sky130_vsdinv.lib sky130_vsdinv.gds "$R/Day4/"
cp sky130_vsdinv.lef sky130_vsdinv.lib sky130_vsdinv.gds "$R/designs/picorv32a/src/"
cat sky130_vsdinv.lef
