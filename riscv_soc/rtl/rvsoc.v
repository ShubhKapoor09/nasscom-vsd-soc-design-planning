// rvsoc — a small RISC-V system-on-chip built around the picorv32 core
// (the same core that is hardened to GDSII with OpenLANE/Sky130 in this repository).
//
//   +-------------------+        native memory bus        +--------------------------+
//   |  picorv32 (RV32I) |<------------------------------->|  address decoder         |
//   |  hardened IP      |  valid/ready/addr/wdata/wstrb    |   0x0000_0000  RAM 16 KB |
//   +-------------------+                                  |   0x1000_0000  UART      |
//                                                          |   0x2000_0000  GPIO      |
//                                                          |   0x3000_0000  TIMER     |
//                                                          |   0x4000_0000  SIM CTRL  |
//                                                          +--------------------------+
//
// Memory map
//   0x0000_0000 - 0x0000_3FFF  RAM (code + data + stack), initialised from firmware.hex
//   0x1000_0000  UART_DATA     write: transmit byte          read: bit0 = tx busy
//   0x1000_0004  UART_DIV      clock cycles per bit
//   0x2000_0000  GPIO_OUT      8-bit output port (LEDs)
//   0x2000_0004  GPIO_IN       8-bit input port (switches)
//   0x3000_0000  TIMER_COUNT   free-running 32-bit counter
//   0x4000_0000  SIM_CTRL      write: test status (testbench only, ignored on silicon)
//
// The core is instantiated by module name only, so the same SoC wrapper is simulated with
// either the picorv32 RTL or the post-route gate-level netlist of the hardened chip.

`timescale 1ns/1ps
module rvsoc #(
    parameter MEM_WORDS = 4096,                 // 16 KB
    parameter FIRMWARE  = "firmware.hex",
    parameter [15:0] UART_DIV_RESET = 16'd16
) (
    input             clk,
    input             resetn,
    output            uart_tx,
    output reg  [7:0] gpio_out,
    input       [7:0] gpio_in,
    output reg        sim_done,
    output reg [31:0] sim_status,
    output            trap
);
    // ---------------- CPU core ----------------
    wire        mem_valid, mem_instr;
    reg         mem_ready;
    wire [31:0] mem_addr, mem_wdata;
    wire [3:0]  mem_wstrb;
    reg  [31:0] mem_rdata;

    picorv32 cpu (
`ifdef GL
        .VPWR(1'b1), .VGND(1'b0),
`endif
        .clk(clk), .resetn(resetn), .trap(trap),
        .mem_valid(mem_valid), .mem_instr(mem_instr), .mem_ready(mem_ready),
        .mem_addr(mem_addr), .mem_wdata(mem_wdata), .mem_wstrb(mem_wstrb), .mem_rdata(mem_rdata),
        .mem_la_read(), .mem_la_write(), .mem_la_addr(), .mem_la_wdata(), .mem_la_wstrb(),
        .pcpi_valid(), .pcpi_insn(), .pcpi_rs1(), .pcpi_rs2(),
        .pcpi_wr(1'b0), .pcpi_rd(32'b0), .pcpi_wait(1'b0), .pcpi_ready(1'b0),
        .irq(32'b0), .eoi(), .trace_valid(), .trace_data()
    );

    // ---------------- RAM ----------------
    reg [31:0] ram [0:MEM_WORDS-1];
    initial $readmemh(FIRMWARE, ram);

    // ---------------- UART TX (8N1) ----------------
    reg [15:0] uart_div;
    reg [15:0] uart_cnt;
    reg [9:0]  uart_shift;          // stop, data[7:0], start
    reg [3:0]  uart_bits;
    wire       uart_busy = (uart_bits != 0);
    assign uart_tx = uart_busy ? uart_shift[0] : 1'b1;

    // ---------------- TIMER ----------------
    reg [31:0] timer;

    // ---------------- Bus / address decoder ----------------
    wire sel_ram  = (mem_addr[31:28] == 4'h0) && (mem_addr[27:2] < MEM_WORDS);
    wire sel_uart = (mem_addr[31:28] == 4'h1);
    wire sel_gpio = (mem_addr[31:28] == 4'h2);
    wire sel_tmr  = (mem_addr[31:28] == 4'h3);
    wire sel_sim  = (mem_addr[31:28] == 4'h4);
    wire [31:0] widx = {4'b0, mem_addr[27:2]};

    always @(posedge clk) begin
        timer <= resetn ? timer + 1 : 32'd0;

        // UART bit engine
        if (!resetn) begin
            uart_div <= UART_DIV_RESET; uart_cnt <= 0; uart_bits <= 0; uart_shift <= 10'h3ff;
        end else if (uart_busy) begin
            if (uart_cnt == uart_div - 1) begin
                uart_cnt   <= 0;
                uart_shift <= {1'b1, uart_shift[9:1]};
                uart_bits  <= uart_bits - 1;
            end else
                uart_cnt <= uart_cnt + 1;
        end

        mem_ready <= 1'b0;
        if (!resetn) begin
            gpio_out <= 8'h00; sim_done <= 1'b0; sim_status <= 32'h0;
        end else if (mem_valid && !mem_ready) begin
            mem_ready <= 1'b1;
            mem_rdata <= 32'h0;
            if (sel_ram) begin
                mem_rdata <= ram[widx];
                if (mem_wstrb[0]) ram[widx][ 7: 0] <= mem_wdata[ 7: 0];
                if (mem_wstrb[1]) ram[widx][15: 8] <= mem_wdata[15: 8];
                if (mem_wstrb[2]) ram[widx][23:16] <= mem_wdata[23:16];
                if (mem_wstrb[3]) ram[widx][31:24] <= mem_wdata[31:24];
            end else if (sel_uart) begin
                if (mem_addr[2] == 1'b0) begin
                    mem_rdata <= {31'b0, uart_busy};
                    if (mem_wstrb[0] && !uart_busy) begin
                        uart_shift <= {1'b1, mem_wdata[7:0], 1'b0};
                        uart_bits  <= 4'd10;
                        uart_cnt   <= 0;
                    end
                end else begin
                    mem_rdata <= {16'b0, uart_div};
                    if (|mem_wstrb) uart_div <= mem_wdata[15:0];
                end
            end else if (sel_gpio) begin
                mem_rdata <= mem_addr[2] ? {24'b0, gpio_in} : {24'b0, gpio_out};
                if (!mem_addr[2] && mem_wstrb[0]) gpio_out <= mem_wdata[7:0];
            end else if (sel_tmr) begin
                mem_rdata <= timer;
            end else if (sel_sim) begin
                if (|mem_wstrb) begin sim_status <= mem_wdata; sim_done <= 1'b1; end
            end
        end
    end
endmodule
