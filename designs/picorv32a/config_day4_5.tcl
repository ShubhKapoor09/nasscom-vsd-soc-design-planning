# Day 4 + Day 5 full RTL-to-GDSII run of picorv32a with the custom sky130_vsdinv cell.
# Starts from the base config and applies the timing-driven settings found in Day 4.
source $::env(DESIGN_DIR)/config.tcl

set ::env(CLOCK_PERIOD)   "10.0"
set ::env(SYNTH_STRATEGY) "DELAY 3"
set ::env(SYNTH_SIZING)   1

# Final signoff checks
set ::env(RUN_KLAYOUT_XOR) 0
