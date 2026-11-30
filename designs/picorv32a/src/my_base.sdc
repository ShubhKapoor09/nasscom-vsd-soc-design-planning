# Base constraints for picorv32a
# Clock period comes from config.tcl (CLOCK_PERIOD). IO delays are 20% of the period.

create_clock [get_ports $::env(CLOCK_PORT)] -name $::env(CLOCK_PORT) -period $::env(CLOCK_PERIOD)

set IO_PCT 0.2
set input_delay_value  [expr {$::env(CLOCK_PERIOD) * $IO_PCT}]
set output_delay_value [expr {$::env(CLOCK_PERIOD) * $IO_PCT}]

set clk_indx [lsearch [all_inputs] [get_port $::env(CLOCK_PORT)]]
set all_inputs_wo_clk [lreplace [all_inputs] $clk_indx $clk_indx]

set_input_delay  $input_delay_value  -clock [get_clocks $::env(CLOCK_PORT)] $all_inputs_wo_clk
set_output_delay $output_delay_value -clock [get_clocks $::env(CLOCK_PORT)] [all_outputs]

# Inputs are driven by an inv_8, outputs see a 17.65 fF load
set_driving_cell -lib_cell sky130_fd_sc_hd__inv_8 -pin Y $all_inputs_wo_clk
set_load [expr {17.65 / 1000.0}] [all_outputs]

set_clock_uncertainty 0.25 [get_clocks $::env(CLOCK_PORT)]
set_clock_transition  0.15 [get_clocks $::env(CLOCK_PORT)]
