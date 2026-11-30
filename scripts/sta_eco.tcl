# Day 4 pre-layout STA (OpenSTA inside OpenROAD) + a simple manual-style ECO:
# upsize cells on the worst setup path (like `replace_cell` in the course lab).
# Env: NETLIST, PERIOD, SDC, OUT_DIR, LIBS (space separated), DO_ECO (0/1)

foreach lib $::env(LIBS) { read_liberty $lib }
read_verilog $::env(NETLIST)
link_design picorv32
set ::env(CLOCK_PORT) clk
set ::env(CLOCK_PERIOD) $::env(PERIOD)
read_sdc $::env(SDC)

proc summary {tag} {
    set wns [sta::worst_slack -max]
    set tns [sta::total_negative_slack -max]
    puts [format "RESULT %-12s WNS=%.4f ns  TNS=%.4f ns" $tag $wns $tns]
}

summary "before_eco"
report_checks -path_delay max -fields {slew cap input_pins fanout} -digits 4 \
    > $::env(OUT_DIR)/sta_worst_path_before.rpt

if { $::env(DO_ECO) } {
    set swaps 0
    for {set pass 0} {$pass < 12} {incr pass} {
        set improved 0
        set pe [lindex [find_timing_paths -path_delay max -group_count 1] 0]
        foreach pin [[$pe path] pins] {
            set inst [$pin instance]
            if { $inst == "NULL" } { continue }
            set iname [get_full_name $inst]
            if { [catch {get_property [get_cells $iname] ref_name} ref] } { continue }
            if { ![regexp {^(sky130_fd_sc_hd__.*)_([0-9]+)$} $ref -> base drive] } { continue }
            foreach new_drive {4 8} {
                if { $new_drive <= $drive } { continue }
                set new_ref ${base}_$new_drive
                if { [get_lib_cells -quiet */$new_ref] == "" } { continue }
                set before [sta::worst_slack -max]
                replace_cell $iname $new_ref
                set after [sta::worst_slack -max]
                if { $after > $before + 0.001 } {
                    puts [format "ECO   %-10s %s -> %s   WNS %.4f -> %.4f" $iname $ref $new_ref $before $after]
                    incr swaps; set improved 1
                    break
                } else {
                    replace_cell $iname $ref
                }
            }
        }
        if { !$improved } { break }
    }
    puts "ECO swaps: $swaps"
    summary "after_eco"
    report_checks -path_delay max -fields {slew cap input_pins fanout} -digits 4 \
        > $::env(OUT_DIR)/sta_worst_path_after.rpt
    write_verilog $::env(OUT_DIR)/picorv32_eco.v
}
exit
