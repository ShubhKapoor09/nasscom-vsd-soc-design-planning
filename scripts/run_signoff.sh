#!/usr/bin/env bash
# Day 5 signoff (resume after routing). Writes ~/vsd/day5.log and ~/vsd/day5.done.
cd "$HOME/vsd"
rm -f day5.done
bash ol_run.sh designs/picorv32a/run_day5_signoff.tcl > day5.log 2>&1
echo $? > day5.done
