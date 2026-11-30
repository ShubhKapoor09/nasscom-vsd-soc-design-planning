// Simulation model for the one cell of the hardened netlist that is not in the PDK's
// sky130_fd_sc_hd.v: the custom inverter designed and characterised in Day 3/4.
`timescale 1ns/1ps

module sky130_vsdinv (input A, output Y, input VPWR, input VGND);
    assign Y = ~A;
endmodule
