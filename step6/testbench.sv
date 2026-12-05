// ============================================================
// STEP 6 testbench: THE CAMPAIGN
// Plant every possible single fault (2,704 of them), one at a time,
// run all 3 algorithms on each, and count how many each algorithm catches.
// The memory now starts with RANDOM values each run, like a real power-up.
// ============================================================
`timescale 1ns/1ps
module tb_step6;
  localparam N = 16;
  reg        clk = 0, rst_n = 0, start = 0;
  reg  [1:0] alg = 0;
  wire [3:0] addr, fail_addr;
  wire [2:0] fail_elem;
  wire       we, wdata, rdata, done, fail;

  always #5 clk = ~clk;

  mbist_ctrl u_bist (.clk(clk), .rst_n(rst_n), .start(start), .alg(alg), .addr(addr),
                     .we(we), .wdata(wdata), .rdata(rdata), .done(done),
                     .fail(fail), .fail_addr(fail_addr), .fail_elem(fail_elem));
  sram       u_mem  (.clk(clk), .we(we), .wdata(wdata), .addr(addr), .rdata(rdata));

  // ----- score board -----
  integer tot [1:6];          // how many faults of each type were planted
  integer det [0:17];         // det[alg*6 + type-1] = how many of that type the algorithm caught
  integer t, a, v, s, f, i, total, sum, runs;
  reg     caught;

  // run one algorithm once on the currently planted fault
  task run_alg(input integer al);
    begin
      alg = al;
      for (i = 0; i < N; i = i + 1) u_mem.mem_cell[i] = $random;   // random power-up values
      if (u_mem.ftype == 1) u_mem.mem_cell[u_mem.vic] = u_mem.fval;  // a stuck cell holds its stuck value
      rst_n = 0; @(negedge clk); rst_n = 1;
      start = 1;
      while (!done) @(negedge clk);
      start = 0; @(negedge clk);
      caught = fail;
      runs = runs + 1;
    end
  endtask

  // plant one fault, run all 3 algorithms, update the score board
  task try_fault(input integer ty, input integer ag, input integer vi, input integer tr, input integer fv);
    integer al;
    begin
      u_mem.ftype = ty; u_mem.agg = ag; u_mem.vic = vi; u_mem.trig = tr; u_mem.fval = fv;
      tot[ty] = tot[ty] + 1;
      for (al = 0; al < 3; al = al + 1) begin
        run_alg(al);
        if (caught) det[al*6 + ty - 1] = det[al*6 + ty - 1] + 1;
      end
    end
  endtask

  initial begin
    for (t = 1; t <= 6; t = t + 1) tot[t] = 0;
    for (t = 0; t < 18; t = t + 1) det[t] = 0;
    runs = 0;
    #12;

    // 0) golden runs: the good memory must pass all three
    u_mem.ftype = 0;
    for (a = 0; a < 3; a = a + 1) begin
      run_alg(a);
      if (caught) $display("ERROR: golden run of algorithm %0d failed!", a);
    end
    $display("Golden runs passed. Planting faults, please wait...");

    // 1) faults on a single cell: SAF and TF
    for (v = 0; v < N; v = v + 1)
      for (s = 0; s < 2; s = s + 1) begin
        try_fault(1, 0, v, 0, s);          // SAF: cell v stuck at s
        try_fault(2, 0, v, s, 0);          // TF : cell v cannot make the transition to s
      end

    // 2) faults on a pair of cells: AF, CFin, CFid, CFst
    for (a = 0; a < N; a = a + 1)
      for (v = 0; v < N; v = v + 1)
        if (a != v) begin
          try_fault(6, a, v, 0, 0);                    // AF  : address a reaches cell v
          for (s = 0; s < 2; s = s + 1) begin
            try_fault(3, a, v, s, 0);                  // CFin: a's transition to s flips v
            for (f = 0; f < 2; f = f + 1) begin
              try_fault(4, a, v, s, f);                // CFid: a's transition to s forces v to f
              try_fault(5, a, v, s, f);                // CFst: while a holds s, v reads f
            end
          end
        end

    // 3) print the results
    total = tot[1] + tot[2] + tot[3] + tot[4] + tot[5] + tot[6];
    $display("");
    $display("FAULT COVERAGE: %0d faults planted, %0d BIST runs", total, runs - 3);
    $display("Fault  Planted    MATS+    March X   March C-");
    for (t = 1; t <= 6; t = t + 1) begin
      case (t)
        1: $write("SAF  "); 2: $write("TF   "); 3: $write("CFin ");
        4: $write("CFid "); 5: $write("CFst "); 6: $write("AF   ");
      endcase
      $display("  %5d   %6.1f%%   %6.1f%%   %6.1f%%", tot[t],
               100.0*det[t-1]/tot[t], 100.0*det[6+t-1]/tot[t], 100.0*det[12+t-1]/tot[t]);
    end
    $display("---------------------------------------------");
    for (a = 0; a < 3; a = a + 1) begin
      sum = 0;
      for (t = 0; t < 6; t = t + 1) sum = sum + det[a*6 + t];
      case (a)
        0: $write("MATS+    : "); 1: $write("March X  : "); 2: $write("March C- : ");
      endcase
      $display("%4d of %0d faults caught = %5.1f%%", sum, total, 100.0*sum/total);
    end
    $finish;
  end
endmodule