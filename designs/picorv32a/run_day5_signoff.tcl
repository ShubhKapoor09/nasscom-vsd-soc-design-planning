# Day 5: GDSII streaming and physical signoff, starting from the routed day4_5 run.
# (OpenLane 1.0.2 cannot resume a run in place, so signoff runs under its own tag.)
package require openlane
prep -design picorv32a -tag day5 -config_file designs/picorv32a/config_day4_5.tcl -overwrite

set rt $::env(DESIGN_DIR)/runs/day4_5/results/routing
set_def     $rt/picorv32.def
set_odb     $rt/picorv32.odb
set_netlist $rt/picorv32.nl.v

# DIE_AREA is normally set by the floorplan step; take it from the routed DEF
set fp [open $rt/picorv32.def r]; set def [read $fp]; close $fp
regexp {UNITS DISTANCE MICRONS (\d+)} $def -> dbu
regexp {DIEAREA \( (\d+) (\d+) \) \( (\d+) (\d+) \)} $def -> x1 y1 x2 y2
set ::env(DIE_AREA) "[expr {$x1/double($dbu)}] [expr {$y1/double($dbu)}] [expr {$x2/double($dbu)}] [expr {$y2/double($dbu)}]"
puts "DIE_AREA = $::env(DIE_AREA)"

run_magic                 ;# GDSII + MAG/MAGLEF views
run_klayout               ;# second GDSII stream-out + PNG
run_magic_spice_export    ;# extracted netlist for LVS
run_lvs
run_magic_drc
run_antenna_check
generate_final_summary_report
