// ============================================================
// STEP 4 testbench: the same faults, tested with all 3 algorithms
// Optional: +VIC=<cell> +VAL=<0/1>  adds your own stuck-at fault
//           +TRACE=<alg>            prints every operation of one algorithm (0, 1 or 2)
// ============================================================
`timescale 1ns/1ps
module tb_step4;
  reg        clk = 0, rst_n = 0, start = 0;
  reg  [1:0] alg = 0;
  wire [3:0] addr, fail_addr;
  wire [2:0] fail_elem;
  wire       we, wdata, rdata, done, fail;
  integer    ops, fail_op, cycles, a, my_vic, my_val, trace = -1;
  reg [8*8-1:0] name;

  always #5 clk = ~clk;

  mbist_ctrl u_bist (.clk(clk), .rst_n(rst_n), .start(start), .alg(alg), .addr(addr),
                     .we(we), .wdata(wdata), .rdata(rdata), .done(done),
                     .fail(fail), .fail_addr(fail_addr), .fail_elem(fail_elem));
  sram       u_mem  (.clk(clk), .we(we), .wdata(wdata), .addr(addr), .rdata(rdata));

  always @(posedge clk) if (u_bist.state == 2) begin
    ops = ops + 1;
    if (alg == trace) begin
      if (we) $display("  op %3d  M%0d  addr %2d  write %b", ops, u_bist.eidx, addr, wdata);
      else    $display("  op %3d  M%0d  addr %2d  read  expect %b  got %b", ops, u_bist.eidx, addr, u_bist.op[0], rdata);
    end
  end
  always @(negedge clk) if (fail && fail_op == 0) fail_op = ops;

  task run_test(input integer al, input integer ft, input integer v, input integer val);
    begin
      alg = al;
      u_mem.ftype = ft; u_mem.vic = v; u_mem.fval = val;   // plant the fault
      ops = 0; fail_op = 0; cycles = 0;
      rst_n = 0; @(negedge clk); rst_n = 1;
      start = 1;
      while (!done) begin @(negedge clk); cycles = cycles + 1; end
      start = 0; @(negedge clk);
      name = (al == 0) ? "MATS+" : (al == 1) ? "March X" : "March C-";
      if (ft == 0) $write("  %-8s  no fault      : ", name);
      else         $write("  %-8s  cell %2d s-a-%0d : ", name, v, val);
      if (fail)         $display("FAIL at address %0d, step M%0d, operation %0d of %0d", fail_addr, fail_elem, fail_op, ops);
      else if (ft == 0) $display("PASS  (%0d operations, %0d clock cycles)", ops, cycles);
      else              $display("PASS  (fault ESCAPED)");
    end
  endtask

  initial begin
    $dumpfile("dump.vcd"); $dumpvars(0, tb_step4);
        if ($value$plusargs("TRACE=%d", trace)) $display("Tracing algorithm %0d", trace);
    #12;
    $display("1) Golden runs: good memory, all 3 algorithms must PASS");
    for (a = 0; a < 3; a = a + 1) run_test(a, 0, 0, 0);
    $display("2) Cell 5 stuck-at-0");
    for (a = 0; a < 3; a = a + 1) run_test(a, 1, 5, 0);
    $display("3) Cell 5 stuck-at-1");
    for (a = 0; a < 3; a = a + 1) run_test(a, 1, 5, 1);
    if ($value$plusargs("VIC=%d", my_vic) && $value$plusargs("VAL=%d", my_val)) begin
      $display("4) Your fault: cell %0d stuck-at-%0d", my_vic, my_val);
      for (a = 0; a < 3; a = a + 1) run_test(a, 1, my_vic, my_val);
    end
    $finish;
  end
endmodule