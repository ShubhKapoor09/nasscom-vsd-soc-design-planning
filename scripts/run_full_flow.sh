#!/usr/bin/env bash
# Day 4 + Day 5: full RTL-to-GDSII flow for picorv32a with the custom cell.
# Writes ~/vsd/day4_5.log and ~/vsd/day4_5.done (exit code) when finished.
cd "$HOME/vsd"
TAG="${1:-day4_5}"
rm -f "$TAG.done"
bash ol_run.sh -- -design picorv32a -config_file designs/picorv32a/config_day4_5.tcl -tag "$TAG" -overwrite > "$TAG.log" 2>&1
echo $? > "$TAG.done"
