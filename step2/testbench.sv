// ============================================================
// STEP 2 testbench: run MATS+ on the good SRAM, print every operation
// ============================================================
`timescale 1ns/1ps
module tb_step2;
  reg        clk = 0, rst_n = 0, start = 0;
  wire [3:0] addr, fail_addr;
  wire [2:0] fail_elem;
  wire       we, wdata, rdata, done, fail;
  integer    cycles = 0, ops = 0;

  always #5 clk = ~clk;                       // 10 ns clock

  // Connect the controller and the memory together
  mbist_ctrl u_bist (.clk(clk), .rst_n(rst_n), .start(start), .addr(addr),
                     .we(we), .wdata(wdata), .rdata(rdata), .done(done),
                     .fail(fail), .fail_addr(fail_addr), .fail_elem(fail_elem));
  sram       u_mem  (.clk(clk), .we(we), .wdata(wdata), .addr(addr), .rdata(rdata));

  // Print every operation the MBIST performs (just for learning)
  always @(posedge clk) if (u_bist.state == 2) begin
    ops = ops + 1;
    if (we) $display("op %2d  M%0d  addr %2d  write %b", ops, u_bist.eidx, addr, wdata);
    else if (rdata === u_bist.op[0])
            $display("op %2d  M%0d  addr %2d  read  expect %b  got %b  OK", ops, u_bist.eidx, addr, u_bist.op[0], rdata);
    else    $display("op %2d  M%0d  addr %2d  read  expect %b  got %b  MISMATCH", ops, u_bist.eidx, addr, u_bist.op[0], rdata);
  end

  initial begin
    $dumpfile("dump.vcd"); $dumpvars(0, tb_step2);
    #12 rst_n = 1;                            // release reset
    @(negedge clk) start = 1;                 // start the BIST
    while (!done) begin @(negedge clk); cycles = cycles + 1; end
    start = 0;
    $display("--------------------------------------------------");
    $display("MBIST finished: %0d operations, %0d clock cycles", ops, cycles);
    if (fail) $display("RESULT: FAIL at address %0d in step M%0d", fail_addr, fail_elem);
    else      $display("RESULT: PASS - the memory has no faults MATS+ can detect");
    $display("--------------------------------------------------");
    $finish;
  end
endmodule