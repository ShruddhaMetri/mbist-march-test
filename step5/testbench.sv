// ============================================================
// STEP 5 testbench: one example of each fault type, tested with all 3 algorithms
// The memory starts with all cells = 0, so results are repeatable.
// Your own fault: +FT=<type> +AGG=<cell> +VIC=<cell> +TRIG=<0/1> +VAL=<0/1>
//   types: 1 SAF, 2 TF, 3 CFin, 4 CFid, 5 CFst, 6 AF
// ============================================================
`timescale 1ns/1ps
module tb_step5;
  reg        clk = 0, rst_n = 0, start = 0;
  reg  [1:0] alg = 0;
  wire [3:0] addr, fail_addr;
  wire [2:0] fail_elem;
  wire       we, wdata, rdata, done, fail;
  integer    ops, fail_op, cycles, a, i, ft, ag, vi, tr, fv;

  always #5 clk = ~clk;

  mbist_ctrl u_bist (.clk(clk), .rst_n(rst_n), .start(start), .alg(alg), .addr(addr),
                     .we(we), .wdata(wdata), .rdata(rdata), .done(done),
                     .fail(fail), .fail_addr(fail_addr), .fail_elem(fail_elem));
  sram       u_mem  (.clk(clk), .we(we), .wdata(wdata), .addr(addr), .rdata(rdata));

  always @(posedge clk) if (u_bist.state == 2) ops = ops + 1;
  always @(negedge clk) if (fail && fail_op == 0) fail_op = ops;

  // run one algorithm on the currently planted fault
  task run_alg(input integer al);
    begin
      alg = al;
      for (i = 0; i < 16; i = i + 1) u_mem.mem_cell[i] = 0;   // power-up: all cells 0
      ops = 0; fail_op = 0; cycles = 0;
      rst_n = 0; @(negedge clk); rst_n = 1;
      start = 1;
      while (!done) begin @(negedge clk); cycles = cycles + 1; end
      start = 0; @(negedge clk);
      if      (al == 0) $write("    MATS+    : ");
      else if (al == 1) $write("    March X  : ");
      else              $write("    March C- : ");
      if (fail)                     $display("FAIL at address %0d, step M%0d, operation %0d of %0d", fail_addr, fail_elem, fail_op, ops);
      else if (u_mem.ftype == 0)    $display("PASS  (%0d operations)", ops);
      else                          $display("PASS  -> fault ESCAPED");
    end
  endtask

  // plant one fault, then run all 3 algorithms on it
  task test_fault(input integer t, input integer g, input integer v, input integer r, input integer f);
    begin
      u_mem.ftype = t; u_mem.agg = g; u_mem.vic = v; u_mem.trig = r; u_mem.fval = f;
      for (a = 0; a < 3; a = a + 1) run_alg(a);
    end
  endtask

  initial begin
    $dumpfile("dump.vcd"); $dumpvars(0, tb_step5);
    #12;
    $display("0) No fault (golden run)");                              test_fault(0, 0, 0, 0, 0);
    $display("1) SAF : cell 5 stuck-at-0");                            test_fault(1, 0, 5, 0, 0);
    $display("2) TF  : cell 3 cannot RISE (0 -> 1)");                  test_fault(2, 0, 3, 1, 0);
    $display("3) TF  : cell 3 cannot FALL (1 -> 0)");                  test_fault(2, 0, 3, 0, 0);
    $display("4) AF  : address 4 reaches cell 7");                     test_fault(6, 4, 7, 0, 0);
    $display("5) CFin: cell 2 rising FLIPS cell 8");                   test_fault(3, 2, 8, 1, 0);
    $display("6) CFid: cell 3 falling FORCES cell 9 to 0");            test_fault(4, 3, 9, 0, 0);
    $display("7) CFst: while cell 6 holds 1, cell 4 reads 0");         test_fault(5, 6, 4, 1, 0);
    if ($value$plusargs("FT=%d", ft)) begin
      ag = 0; vi = 0; tr = 0; fv = 0;
      if ($value$plusargs("AGG=%d", ag)) ;
      if ($value$plusargs("VIC=%d", vi)) ;
      if ($value$plusargs("TRIG=%d", tr)) ;
      if ($value$plusargs("VAL=%d", fv)) ;
      $display("8) Your fault: type %0d, agg %0d, vic %0d, trig %0d, val %0d", ft, ag, vi, tr, fv);
      test_fault(ft, ag, vi, tr, fv);
    end
    $finish;
  end
endmodule