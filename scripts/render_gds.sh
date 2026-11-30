#!/usr/bin/env bash
# Usage: bash render_gds.sh <run_dir> <out_png> [w] [h] ["x1 y1 x2 y2" in um]
set -euo pipefail
RUN="$1"; OUT="$2"; W="${3:-1600}"; H="${4:-1600}"; WIN="${5:-}"
PDK_ROOT="$(realpath "${PDK_ROOT:-$HOME/.ciel}")"
IMAGE="$(docker images --format '{{.Repository}}:{{.Tag}}' | grep -m1 'openroad-project/openlane')"
TMP="$(mktemp -d "$HOME/vsd/kl.XXXX")"
tr -d '\r' < "$(dirname "$0")/render_gds.py" > "$TMP/render_gds.py" 2>/dev/null || cp "$HOME/vsd/render_gds.py" "$TMP/"
docker run --rm -v "$HOME":"$HOME" -v "$PDK_ROOT":"$PDK_ROOT" -u "$(id -u):$(id -g)" -e HOME="$TMP" "$IMAGE" \
  klayout -zz -r "$TMP/render_gds.py" -rd gds="$RUN/results/final/gds/picorv32.gds" \
  -rd lyp="$PDK_ROOT/sky130A/libs.tech/klayout/tech/sky130A.lyp" -rd out="$TMP/out.png" \
  -rd w="$W" -rd h="$H" -rd win="$WIN"
cp "$TMP/out.png" "$OUT" && rm -rf "$TMP" && echo "wrote $OUT"
