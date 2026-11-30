#!/usr/bin/env bash
# Day 4: pre-layout STA of the two synthesis strategies (+ ECO on the DELAY 3 netlist).
# Usage: bash day4_sta.sh <repo_dir> [period]
set -euo pipefail
R="$1"; PERIOD="${2:-10.0}"
OL="$HOME/vsd/OpenLane"; D="$OL/designs/picorv32a"
PDK_ROOT="$(realpath "${PDK_ROOT:-$HOME/.ciel}")"
IMAGE="$(docker images --format '{{.Repository}}:{{.Tag}}' | grep -m1 'openroad-project/openlane')"
LIBS="$PDK_ROOT/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib $D/src/sky130_vsdinv.lib"
tr -d '\r' < "$R/scripts/sta_eco.tcl" > "$HOME/vsd/sta_eco.tcl"
mkdir -p "$R/Day4/sta"

for tag in d4_area0 d4_delay3; do
  OUT="$HOME/vsd/sta_$tag"; mkdir -p "$OUT"
  ECO=0; [ "$tag" = d4_delay3 ] && ECO=1
  docker run --rm -v "$HOME":"$HOME" -v "$PDK_ROOT":"$PDK_ROOT" -u "$(id -u):$(id -g)" \
    -e NETLIST="$D/runs/$tag/results/synthesis/picorv32.v" -e PERIOD="$PERIOD" \
    -e SDC="$D/src/my_base.sdc" -e OUT_DIR="$OUT" -e LIBS="$LIBS" -e DO_ECO="$ECO" \
    "$IMAGE" sta -exit "$HOME/vsd/sta_eco.tcl" > "$OUT/sta.log" 2>&1 || true
  echo "== $tag"; grep -E "^(RESULT|ECO)" "$OUT/sta.log" || tail -20 "$OUT/sta.log"
  cp "$OUT"/*.rpt "$R/Day4/sta/" 2>/dev/null || true
  for f in "$OUT"/sta_worst_path_*.rpt; do [ -f "$f" ] && cp "$f" "$R/Day4/sta/${tag}_$(basename "$f")"; done
  grep -E "^(RESULT|ECO)" "$OUT/sta.log" > "$R/Day4/sta/${tag}_summary.txt" || true
done
rm -f "$R"/Day4/sta/sta_worst_path_*.rpt
