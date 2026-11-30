# Day 1 + Day 2: synthesis, floorplan and placement of picorv32a (no custom cell)
package require openlane
prep -design picorv32a -tag day1_2 -overwrite
run_synthesis
run_floorplan
run_placement
