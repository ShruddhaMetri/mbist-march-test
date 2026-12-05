// ============================================================
// STEP 7 testbench: one coupling fault, March X vs March C-, saved as a waveform
// Fault: CFid <down;0>  when cell 3 falls (1 -> 0), cell 9 is forced to 0
// ============================================================
`timescale 1ns/1ps
module tb_step7;
  reg        clk = 0, rst_n = 0, start = 0;
  reg  [1:0] alg = 0;
  wire [3:0] addr, fail_addr;
  wire [2:0] fail_elem;
  wire       we, wdata, rdata, done, fail;
  integer    i, t0;

  // probes so we can SEE the aggressor and victim cells in the waveform
  wire cell3 = u_mem.mem_cell[3];
  wire cell9 = u_mem.mem_cell[9];
  wire [2:0] step = u_bist.eidx;      // current March step (M0..M5)
  wire [1:0] op   = u_bist.op;        // current operation: 0 r0, 1 r1, 2 w0, 3 w1

  always #5 clk = ~clk;

  mbist_ctrl u_bist (.clk(clk), .rst_n(rst_n), .start(start), .alg(alg), .addr(addr),
                     .we(we), .wdata(wdata), .rdata(rdata), .done(done),
                     .fail(fail), .fail_addr(fail_addr), .fail_elem(fail_elem));
  sram       u_mem  (.clk(clk), .we(we), .wdata(wdata), .addr(addr), .rdata(rdata));

  // record ONLY the interesting window: 1630 ns to 1790 ns (March C-, step M2)
  initial begin
    #1630 $dumpon;                             // start recording at 1630 ns
    #160  $dumpoff;                            // stop recording at 1790 ns
  end

  always @(posedge fail) $display("    fail went high at time %0d ns", $time);

  task run_alg(input integer al);
    begin
      alg = al;
      for (i = 0; i < 16; i = i + 1) u_mem.mem_cell[i] = 0;
      rst_n = 0; @(negedge clk); rst_n = 1;
      t0 = $time;
      start = 1;
      while (!done) @(negedge clk);
      start = 0; @(negedge clk);
      $write("%s (started at %0d ns): ", al == 1 ? "March X " : "March C-", t0);
      if (fail) $display("FAIL at address %0d, step M%0d", fail_addr, fail_elem);
      else      $display("PASS  -> fault ESCAPED");
    end
  endtask

  initial begin
    $dumpfile("dump.vcd"); $dumpvars(0, tb_step7);
    $dumpoff;                                  // pause recording at the start
    u_mem.ftype = 4; u_mem.agg = 3; u_mem.vic = 9; u_mem.trig = 0; u_mem.fval = 0;
    $display("Fault: CFid, when cell 3 falls (1 -> 0), cell 9 is forced to 0");
    #12;
    run_alg(1);      // March X
    run_alg(2);      // March C-
    $finish;
  end
endmodule