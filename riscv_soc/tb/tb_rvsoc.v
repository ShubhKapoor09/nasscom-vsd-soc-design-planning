// Testbench for rvsoc: clock/reset, a serial UART receiver that decodes the TX line,
// a GPIO monitor, and pass/fail reporting through the SIM_CTRL register.
`timescale 1ns/1ps
`ifndef FW
  `define FW "firmware.hex"
`endif
`ifndef OUT
  `define OUT "sim"
`endif

module tb;
    localparam UART_DIV = 16;
    localparam MAX_CYCLES = 2_000_000;

    reg clk = 1'b0, resetn = 1'b0;
    always #10 clk = ~clk;                 // 50 MHz

    wire        uart_tx, sim_done, trap;
    wire [7:0]  gpio_out;
    wire [31:0] sim_status;

    rvsoc #(.FIRMWARE(`FW), .UART_DIV_RESET(UART_DIV)) dut (
        .clk(clk), .resetn(resetn), .uart_tx(uart_tx),
        .gpio_out(gpio_out), .gpio_in(8'hA5),
        .sim_done(sim_done), .sim_status(sim_status), .trap(trap)
    );

    integer cycles = 0;
    always @(posedge clk) cycles <= cycles + 1;

    integer flog, fgpio;
    initial begin
        flog  = $fopen({`OUT, "_uart.log"}, "w");
        fgpio = $fopen({`OUT, "_gpio.log"}, "w");
`ifdef VCD
        $dumpfile({`OUT, ".vcd"});
        $dumpvars(1, tb);              // top-level SoC pins only (uart_tx, gpio_out, ...)
        $dumpvars(1, tb.dut.cpu.mem_valid, tb.dut.cpu.mem_instr);
`endif
        repeat (20) @(posedge clk);
        resetn = 1'b1;
    end

    // ---- UART receiver (8N1, sampled in the middle of each bit) ----
    reg [7:0] ch;
    integer i;
    initial begin
        wait (resetn);
        forever begin
            @(negedge uart_tx);
            repeat (UART_DIV / 2) @(posedge clk);
            for (i = 0; i < 8; i = i + 1) begin
                repeat (UART_DIV) @(posedge clk);
                ch[i] = uart_tx;
            end
            repeat (UART_DIV) @(posedge clk);
            $write("%c", ch);
            $fwrite(flog, "%c", ch);
            $fflush(flog);
        end
    end

    // ---- GPIO monitor ----
    always @(gpio_out) if (resetn) $fwrite(fgpio, "cycle %0d  gpio_out = %b\n", cycles, gpio_out);

    // ---- End of test ----
    always @(posedge clk) begin
        if (sim_done) begin
            repeat (40 * UART_DIV) @(posedge clk);     // let the last UART byte drain
            $display("\n[TB] SIM_CTRL = 0x%08h -> %s  (%0d cycles)", sim_status,
                     sim_status == 32'h0000_0001 ? "PASS" : "FAIL", cycles);
            $fwrite(flog, "\n[TB] SIM_CTRL = 0x%08h -> %s  (%0d cycles)\n", sim_status,
                    sim_status == 32'h0000_0001 ? "PASS" : "FAIL", cycles);
            $fclose(flog); $fclose(fgpio);
            $finish;
        end
        if (trap) begin
            $display("\n[TB] CPU TRAP at cycle %0d", cycles);
            $finish;
        end
        if (cycles > MAX_CYCLES) begin
            $display("\n[TB] TIMEOUT after %0d cycles", cycles);
            $finish;
        end
    end
endmodule
