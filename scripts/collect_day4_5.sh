#!/usr/bin/env bash
# Copy Day 4 (CTS) and Day 5 (routing, SPEF, signoff) results of the full run into the repo
# and render the layouts.
# Usage: bash collect_day4_5.sh <repo_dir> [tag]
set -uo pipefail
R="$1"; TAG="${2:-final}"
RUN="$HOME/vsd/OpenLane/designs/picorv32a/runs/$TAG"
mkdir -p "$R/Day4/cts" "$R/Day5/routing" "$R/Day5/signoff" "$R/Day5/final" "$R/images/day4" "$R/images/day5"

# --- reports
cp "$RUN"/reports/cts/*sta.summary.rpt "$RUN"/reports/cts/*sta.skew.rpt "$RUN"/reports/cts/*sta.max.rpt "$R/Day4/cts/" 2>/dev/null
grep -E "CTS-00(03|04|05|08|12|13|18|27|35)|CTS-0100" "$RUN"/logs/cts/*-cts.log > "$R/Day4/cts/cts_summary.txt"
cp "$RUN"/reports/routing/*.drc "$RUN"/reports/routing/*wire_lengths.csv "$R/Day5/routing/" 2>/dev/null
grep -E "Total wire length|Total number of vias|Number of violations|Completing 100%" "$RUN"/logs/routing/*-detailed.log | tail -15 > "$R/Day5/routing/detailed_routing_summary.txt"
cp "$RUN"/reports/signoff/*rcx_sta.summary.rpt "$RUN"/reports/signoff/*rcx_sta.skew.rpt \
   "$RUN"/reports/signoff/*rcx_sta.power.rpt "$RUN"/reports/signoff/*rcx_sta.max.rpt \
   "$RUN"/reports/signoff/*rcx_sta.min.rpt "$R/Day5/signoff/" 2>/dev/null
for d in "$RUN"/reports/signoff/*-mca; do
  for f in "$d"/*summary.rpt; do [ -f "$f" ] && cp "$f" "$R/Day5/signoff/mca_$(basename "$f")"; done
done
cp "$RUN"/reports/signoff/*irdrop*.rpt "$R/Day5/signoff/" 2>/dev/null
for f in "$RUN"/reports/signoff/*drc.rpt "$RUN"/reports/signoff/*lvs*.rpt "$RUN"/reports/signoff/*antenna*.rpt \
         "$RUN"/reports/signoff/*.lvs.rpt "$RUN"/logs/signoff/*lvs*.log; do
  [ -f "$f" ] && cp "$f" "$R/Day5/signoff/"
done
cp "$RUN"/reports/manufacturability.rpt "$RUN"/reports/metrics.csv "$R/Day5/" 2>/dev/null
cp "$RUN"/reports/signoff/*drc* "$R/Day5/signoff/" 2>/dev/null

# --- final views (compressed)
gzip -9c "$RUN/results/final/gds/picorv32.gds"   > "$R/Day5/final/picorv32.gds.gz"
gzip -9c "$RUN/results/final/spef/picorv32.spef" > "$R/Day5/final/picorv32.spef.gz"
gzip -9c "$RUN/results/final/def/picorv32.def"   > "$R/Day5/final/picorv32.def.gz"
cp "$RUN/results/final/verilog/gl/picorv32.v" "$R/Day5/final/picorv32.gl.v" 2>/dev/null
gzip -9f "$R/Day5/final/picorv32.gl.v" 2>/dev/null
ls -la "$R/Day5/final"

# --- pictures
cd "$HOME/vsd"
WIN=$(python3 - "$RUN/results/final/def/picorv32.def" <<'EOF'
import re, sys
d = open(sys.argv[1]).read()
u = int(re.search(r"UNITS DISTANCE MICRONS (\d+)", d).group(1))
m = re.search(r"- (\S+) sky130_vsdinv \+ (?:PLACED|FIXED) \( (\d+) (\d+) \)", d)
x, y = int(m.group(2)) / u, int(m.group(3)) / u
print(f"{x-6:.2f} {y-5:.2f} {x+7.4:.2f} {y+7.7:.2f}")
print(m.group(1), file=sys.stderr)
EOF
)
echo "vsdinv window: $WIN"
bash render_def.sh "$RUN" results/cts/picorv32.def           "$R/images/day4/cts.png" 1600
bash render_def.sh "$RUN" results/final/def/picorv32.def     "$R/images/day4/vsdinv_in_layout.png" 1200 "$WIN"
bash render_def.sh "$RUN" results/final/def/picorv32.def     "$R/images/day5/routed.png" 1600
python3 - "$RUN/results/final/def/picorv32.def" > /tmp/win2 <<'EOF'
import re, sys
d = open(sys.argv[1]).read()
u = int(re.search(r"UNITS DISTANCE MICRONS (\d+)", d).group(1))
x2, y2 = map(int, re.search(r"DIEAREA \( \d+ \d+ \) \( (\d+) (\d+) \)", d).groups())
cx, cy = x2 / u / 2, y2 / u / 2
print(f"{cx-25:.2f} {cy-25:.2f} {cx+25:.2f} {cy+25:.2f}")
EOF
bash render_def.sh "$RUN" results/final/def/picorv32.def     "$R/images/day5/routed_zoom.png" 1400 "$(cat /tmp/win2)"
