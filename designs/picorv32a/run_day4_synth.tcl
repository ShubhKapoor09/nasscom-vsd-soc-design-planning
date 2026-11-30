# Day 4: pre-layout timing experiments with the custom sky130_vsdinv cell plugged in.
# Same tight clock, two synthesis strategies.
package require openlane
set d4_period 5.0

foreach {tag strategy sizing} {d4_area0 "AREA 0" 0  d4_delay3 "DELAY 3" 1} {
    prep -design picorv32a -tag $tag -overwrite
    set ::env(CLOCK_PERIOD) $d4_period
    set ::env(SYNTH_STRATEGY) $strategy
    set ::env(SYNTH_SIZING) $sizing
    run_synthesis
}
