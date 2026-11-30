# picorv32a design configuration (OpenLane 1, Sky130A / sky130_fd_sc_hd)
# Design-level settings override the defaults in OpenLane/configuration/*.tcl
# and the PDK/SCL-specific file sky130A_sky130_fd_sc_hd_config.tcl (if present).

set ::env(DESIGN_NAME)    "picorv32"
set ::env(VERILOG_FILES)  "$::env(DESIGN_DIR)/src/picorv32a.v"

set ::env(CLOCK_PORT)     "clk"
set ::env(CLOCK_NET)      $::env(CLOCK_PORT)
set ::env(CLOCK_PERIOD)   "24.0"

# Floorplan (Day 2)
set ::env(FP_CORE_UTIL)        35
set ::env(PL_TARGET_DENSITY)   0.55
set ::env(FP_IO_MODE)          1

# Constraints used for STA
set ::env(BASE_SDC_FILE)  "$::env(DESIGN_DIR)/src/my_base.sdc"

# Custom standard cell (Day 4): sky130_vsdinv. Only picked up once its LEF and
# the libs that contain it have been copied into src/.
set custom_lefs [glob -nocomplain $::env(DESIGN_DIR)/src/*.lef]
if { [llength $custom_lefs] > 0 && ![info exists ::env(NO_CUSTOM_CELL)] } {
    set ::env(EXTRA_LEFS) $custom_lefs
    set ::env(EXTRA_LIBS) "$::env(DESIGN_DIR)/src/sky130_vsdinv.lib"
    # Full layout of the cell, so Magic/KLayout can stream it into the final GDSII
    set ::env(EXTRA_GDS_FILES) "$::env(DESIGN_DIR)/src/sky130_vsdinv.gds"
    # Make the cell available to ABC technology mapping: PDK typical lib + sky130_vsdinv merged
    # into one file by scripts/setup_design.sh (scripts/merge_lib.py)
    set ::env(LIB_SYNTH) "$::env(DESIGN_DIR)/src/sky130_fd_sc_hd__tt_025C_1v80_vsdinv.lib"
}

# Keep the flow running on timing violations so they can be analysed
set ::env(QUIT_ON_TIMING_VIOLATIONS) 0

set filename $::env(DESIGN_DIR)/$::env(PDK)_$::env(STD_CELL_LIBRARY)_config.tcl
if { [file exists $filename] == 1 } {
    source $filename
}
