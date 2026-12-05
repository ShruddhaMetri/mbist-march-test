// ============================================================
// STEP 3 testbench: plant a stuck-at fault, run MATS+, see if it is caught
// Run 1: no fault   Run 2: cell 5 stuck-at-0   Run 3: cell 5 stuck-at-1
// Run 4: YOUR choice, set from the command line: +VIC=<cell> +VAL=<0 or 1>
// ============================================================
`timescale 1ns/1ps
module tb_step3;
  reg        clk = 0, rst_n = 0, start = 0;
  wire [3:0] addr, fail_addr;
  wire [2:0] fail_elem;
  wire       we, wdata, rdata, done, fail;
  integer    ops, fail_op, my_vic, my_val;

  always #5 clk = ~clk;

  mbist_ctrl u_bist (.clk(clk), .rst_n(rst_n), .start(start), .addr(addr),
                     .we(we), .wdata(wdata), .rdata(rdata), .done(done),
                     .fail(fail), .fail_addr(fail_addr), .fail_elem(fail_elem));
  sram       u_mem  (.clk(clk), .we(we), .wdata(wdata), .addr(addr), .rdata(rdata));

  // count operations, and remember which operation number failed first
  always @(posedge clk) if (u_bist.state == 2) ops = ops + 1;
  always @(negedge clk) if (fail && fail_op == 0) fail_op = ops;

  // plant a fault, run MATS+ once, print the result
  task run_test(input integer ft, input integer v, input integer val);
    begin
      u_mem.ftype = ft; u_mem.vic = v; u_mem.fval = val;   // PLANT THE FAULT
      ops = 0; fail_op = 0;
      rst_n = 0; @(negedge clk); rst_n = 1;                // reset the MBIST
      start = 1;
      while (!done) @(negedge clk);                       // wait until finished
      start = 0; @(negedge clk);
      if (ft == 0) $write("No fault                : ");
      else         $write("Cell %2d stuck-at-%0d      : ", v, val);
      if (fail) $display("FAIL at address %0d, step M%0d, operation %0d of 80", fail_addr, fail_elem, fail_op);
      else if (ft == 0) $display("PASS (memory is good)");
      else      $display("PASS (fault ESCAPED, not detected)");
    end
  endtask

  initial begin
    $dumpfile("dump.vcd"); $dumpvars(0, tb_step3);
    #12;
    run_test(0, 0, 0);     // Run 1: good memory
    run_test(1, 5, 0);     // Run 2: cell 5 stuck-at-0
    run_test(1, 5, 1);     // Run 3: cell 5 stuck-at-1
    if ($value$plusargs("VIC=%d", my_vic) && $value$plusargs("VAL=%d", my_val))
      run_test(1, my_vic, my_val);   // Run 4: your own fault
    $finish;
  end
endmodule