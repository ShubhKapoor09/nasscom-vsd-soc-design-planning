#!/usr/bin/env bash
# Run OpenLane inside its Docker container.
#   bash ol_run.sh <script.tcl>        -> interactive mode with a TCL script (path relative to OpenLane root)
#   bash ol_run.sh -- <flow.tcl args>  -> non-interactive (full) flow, e.g. -- -design picorv32a -tag t1
set -euo pipefail
OL="${OL:-$HOME/vsd/OpenLane}"
PDK_ROOT="$(realpath "${PDK_ROOT:-$HOME/.ciel}")"
IMAGE="${IMAGE:-$(docker images --format '{{.Repository}}:{{.Tag}}' | grep -m1 'openroad-project/openlane')}"
if [ "$1" = "--" ]; then shift; ARGS=("$@"); else ARGS=(-interactive -file "$1"); fi
cd "$OL"
docker run --rm \
  -v "$OL":/openlane -v "$OL/designs":/openlane/install \
  -v "$HOME":"$HOME" -v "$PDK_ROOT":"$PDK_ROOT" \
  -e PDK_ROOT="$PDK_ROOT" -e PDK=sky130A -e STD_CELL_LIBRARY=sky130_fd_sc_hd \
  -u "$(id -u):$(id -g)" -w /openlane -e PWD=/openlane -e HOME="$HOME" \
  "$IMAGE" ./flow.tcl "${ARGS[@]}"
