#!/usr/bin/env bash
# Render a DEF (with its merged LEF) to PNG using Magic inside the OpenLane container.
# Usage: bash render_def.sh <run_dir> <def_rel_to_run> <out_png> [width_px] ["x1 y1 x2 y2" window in um]
set -euo pipefail
RUN="$1"; DEF="$2"; OUT="$3"; W="${4:-1600}"; WIN="${5:-}"
PDK_ROOT="$(realpath "${PDK_ROOT:-$HOME/.ciel}")"
IMAGE="$(docker images --format '{{.Repository}}:{{.Tag}}' | grep -m1 'openroad-project/openlane')"
TMP="$(mktemp -d "$HOME/vsd/render.XXXX")"
cat > "$TMP/render.tcl" <<EOF
lef read $RUN/tmp/merged.nom.lef
def read $RUN/$DEF
load picorv32
select top cell
expand
EOF
if [ -n "$WIN" ]; then
  read -r X1 Y1 X2 Y2 <<< "$WIN"
  echo "box values ${X1}um ${Y1}um ${X2}um ${Y2}um" >> "$TMP/render.tcl"
fi
cat >> "$TMP/render.tcl" <<EOF
plot pnm $TMP/out $W
quit -noprompt
EOF
timeout 600 docker run --rm -i -e DISPLAY=:0 -e PDK_ROOT="$PDK_ROOT" -e PDK=sky130A \
  -v /tmp/.X11-unix:/tmp/.X11-unix -v "$HOME":"$HOME" \
  -v "$PDK_ROOT":"$PDK_ROOT" -u "$(id -u):$(id -g)" -w "$TMP" "$IMAGE" \
  magic -d XR -noconsole -rcfile "$PDK_ROOT/sky130A/libs.tech/magic/sky130A.magicrc" \
  < "$TMP/render.tcl" > "$TMP/magic.log" 2>&1 || true
if [ -f "$TMP/out.pnm" ]; then
  convert "$TMP/out.pnm" "$OUT" && echo "wrote $OUT"
  rm -rf "$TMP"
else
  echo "render failed, see $TMP/magic.log"; tail -20 "$TMP/magic.log"
fi
