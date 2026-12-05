// STEP 1 testbench: write some cells, read them back, check them
`timescale 1ns/1ps
module tb_sram;
  reg        clk = 0, we = 0, wdata = 0;
  reg  [3:0] addr = 0;
  wire       rdata;
  integer    errors = 0;

  sram dut (.clk(clk), .we(we), .wdata(wdata), .addr(addr), .rdata(rdata));

  always #5 clk = ~clk;                 // clock with a 10 ns period

  task write_cell(input [3:0] a, input d);
    begin
      @(negedge clk); addr = a; wdata = d; we = 1;   // set up the write
      @(negedge clk); we = 0;                         // the write happened at the posedge in between
      $display("WRITE  cell %0d <= %b", a, d);
    end
  endtask

  task read_cell(input [3:0] a, input expected);
    begin
      @(negedge clk); addr = a; we = 0; #1;
      if (rdata === expected) $display("READ   cell %0d  = %b   expected %b   OK", a, rdata, expected);
      else begin
        $display("READ   cell %0d  = %b   expected %b   MISMATCH", a, rdata, expected);
        errors = errors + 1;
      end
    end
  endtask

  initial begin
    $dumpfile("dump.vcd"); $dumpvars(0, tb_sram);

    // 1. A cell that was never written holds an unknown value (x)
    @(negedge clk); addr = 7; #1;
    $display("Power-up: cell 7 = %b (never written, so unknown)", rdata);

    // 2. Write two cells and read them back
    write_cell(5, 1);
    write_cell(6, 0);
    read_cell(5, 1);
    read_cell(6, 0);

    // 3. Overwrite cell 5 and check it changed
    write_cell(5, 0);
    read_cell(5, 0);

    if (errors == 0) $display("STEP 1 PASSED: the SRAM stores and returns data correctly");
    else             $display("STEP 1 FAILED: %0d mismatches", errors);
    $finish;
  end
endmodule