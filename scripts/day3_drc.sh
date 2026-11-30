#!/usr/bin/env bash
# Day 3 DRC lab: run Magic DRC on poly.mag and nwell.mag with the original and the
# fixed sky130A.tech, and render the test layouts.
# Usage: bash day3_drc.sh <repo_dir>
set -uo pipefail
R="$1"; W="$HOME/vsd/drc_tests"
mkdir -p "$R/Day3/drc" "$R/images/day3"
cd "$W"
[ -f sky130A.tech.orig ] || cp sky130A.tech sky130A.tech.orig
python3 "$R/scripts/patch_tech.py" sky130A.tech.orig sky130A_fixed.tech
diff -u sky130A.tech.orig sky130A_fixed.tech > "$R/Day3/drc/sky130A_tech_fix.diff"

run_drc () {  # $1 tech, $2 cell, $3 label
  cp "$1" sky130A.tech
  magic -dnull -noconsole -rcfile .magicrc "$2.mag" <<EOF 2>&1 | grep -E "DRC_|^ *\"|^Error" > "$R/Day3/drc/$2_$3.txt"
drc style drc(full)
select top cell
expand
drc check
drc catchup
puts "DRC_RULE_TYPES [expr {[llength [drc listall why]] / 2}]"
foreach {why boxes} [drc listall why] { puts "DRC_RULE \$why  (count [llength \$boxes])" }
quit -noprompt
EOF
  echo "== $2 / $3"; cat "$R/Day3/drc/$2_$3.txt"
}

for cell in poly nwell; do
  run_drc sky130A.tech.orig "$cell" before
  run_drc sky130A_fixed.tech "$cell" after
done
cp sky130A.tech.orig sky130A.tech

# Pictures of the test structures
export DISPLAY=:0
for cell in poly nwell met3; do
  magic -d XR -noconsole -rcfile .magicrc "$cell.mag" <<EOF >/dev/null 2>&1
select top cell
expand
plot pnm drc_$cell 1400
quit -noprompt
EOF
  convert "drc_$cell.pnm" -resize 60% "$R/images/day3/drc_$cell.png" 2>/dev/null
done
ls -la "$R/images/day3" "$R/Day3/drc"
