#!/usr/bin/env bash
# Copy the picorv32a design (RTL from OpenLane CI designs + this repo's config/SDC/scripts)
# into the OpenLane designs folder.
# Usage: bash setup_design.sh <repo_dir>
set -euo pipefail
R="$1"
OL="${OL:-$HOME/vsd/OpenLane}"
D="$OL/designs/picorv32a"
mkdir -p "$D/src"
cp "$OL/designs/ci/picorv32a/src/picorv32a.v" "$D/src/"
for f in "$R"/designs/picorv32a/*.tcl; do tr -d '\r' < "$f" > "$D/$(basename "$f")"; done
for f in "$R"/designs/picorv32a/src/*; do
  case "$f" in
    *.sdc|*.tcl|*.lef|*.lib) tr -d '\r' < "$f" > "$D/src/$(basename "$f")";;   # text: normalise line endings
    *) cp "$f" "$D/src/";;                                                     # binary (GDS) / RTL: copy as-is
  esac
done
tr -d '\r' < "$R/scripts/ol_run.sh" > "$HOME/vsd/ol_run.sh"

# Single liberty = PDK typical corner + custom sky130_vsdinv cell (used as LIB_SYNTH)
if [ -f "$D/src/sky130_vsdinv.lib" ]; then
  PDK_ROOT="$(realpath "${PDK_ROOT:-$HOME/.ciel}")"
  python3 "$R/scripts/merge_lib.py" \
    "$PDK_ROOT/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib" \
    "$D/src/sky130_vsdinv.lib" "$D/src/sky130_fd_sc_hd__tt_025C_1v80_vsdinv.lib"
fi
ls -la "$D" "$D/src"
