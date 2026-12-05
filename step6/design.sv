// ============================================================
// STEP 5 design: SRAM with all 6 fault types + MBIST controller with 3 algorithms
// ============================================================

// ---------- 1. The SRAM, now with ALL SIX fault types ----------
// ftype: 0 none | 1 SAF | 2 TF | 3 CFin | 4 CFid | 5 CFst | 6 AF
//  SAF : cell vic is stuck at fval
//  TF  : cell vic cannot make one transition (trig=1: cannot rise 0->1, trig=0: cannot fall 1->0)
//  CFin: when aggressor agg is written with a transition TO trig, victim vic FLIPS
//  CFid: when aggressor agg is written with a transition TO trig, victim vic is FORCED to fval
//  CFst: while aggressor agg HOLDS the value trig, victim vic reads as fval
//  AF  : address agg actually reaches cell vic (cell agg can never be reached)
module sram #(parameter AW = 4) (
  input  wire          clk, we, wdata,
  input  wire [AW-1:0] addr,
  output wire          rdata
);
  reg mem_cell [0:(1<<AW)-1];                 // 16 cells, 1 bit each

  // ----- Fault settings: set by the TESTBENCH only -----
  reg [2:0]    ftype = 0;   // which fault type (see table above)
  reg [AW-1:0] agg   = 0;   // aggressor cell (coupling faults) or the wrong address (AF)
  reg [AW-1:0] vic   = 0;   // victim cell: the cell that misbehaves
  reg          trig  = 0;   // trigger: transition direction or aggressor state
  reg          fval  = 0;   // forced / stuck value

  // ADDRESS DECODER: normally cell = address; with an AF, address agg goes to cell vic
  wire [AW-1:0] p = (ftype == 6 && addr == agg) ? vic : addr;

  // READ
  assign rdata = (ftype == 1 && p == vic)                          ? fval :   // SAF
                 (ftype == 5 && p == vic && mem_cell[agg] == trig) ? fval :   // CFst
                 mem_cell[p];                                                  // normal

  // WRITE
  reg old;
  always @(posedge clk) if (we) begin
    old = mem_cell[p];                                       // value before the write
    if (ftype == 1 && p == vic)
      mem_cell[p] <= fval;                                   // SAF: stays stuck
    else if (ftype == 2 && p == vic && old != wdata && wdata == trig)
      mem_cell[p] <= old;                                    // TF: blocked transition, keep old value
    else
      mem_cell[p] <= wdata;                                  // normal write
    // COUPLING: did the aggressor just make a real transition TO the trigger value?
    if (p == agg && old != wdata && wdata == trig) begin
      if (ftype == 3) mem_cell[vic] <= ~mem_cell[vic];       // CFin: victim flips
      if (ftype == 4) mem_cell[vic] <= fval;                 // CFid: victim forced
    end
  end
endmodule

// ---------- 2. The MBIST controller (runs MATS+, March X or March C-) ----------
// alg = 0  MATS+    { M0 (w0) ; M1 up(r0,w1) ; M2 down(r1,w0) }                                  5N
// alg = 1  March X  { M0 (w0) ; M1 up(r0,w1) ; M2 down(r1,w0) ; M3 (r0) }                        6N
// alg = 2  March C- { M0 (w0) ; M1 up(r0,w1) ; M2 up(r1,w0) ; M3 down(r0,w1) ; M4 down(r1,w0) ; M5 (r0) }  10N
module mbist_ctrl #(parameter AW = 4) (
  input  wire          clk,        // clock
  input  wire          rst_n,      // reset (active low: 0 = reset)
  input  wire          start,      // 1 = begin the test
  input  wire [1:0]    alg,        // NEW: which algorithm: 0 = MATS+, 1 = March X, 2 = March C-
  output reg  [AW-1:0] addr,       // address sent to the memory
  output wire          we,         // write enable sent to the memory
  output wire          wdata,      // write data sent to the memory
  input  wire          rdata,      // read data coming back from the memory
  output reg           done,       // 1 = test finished
  output reg           fail,       // 1 = a mismatch was found
  output reg  [AW-1:0] fail_addr,  // address of the first mismatch
  output reg  [2:0]    fail_elem   // March step (M0, M1, M2) of the first mismatch
);
  localparam LAST = (1 << AW) - 1;            // last address = 15

  // FSM states
  localparam S_IDLE = 2'd0, S_LOAD = 2'd1, S_RUN = 2'd2, S_DONE = 2'd3;

  // ----- The March step table -----
  // Each step is 8 bits: [7]valid [6]down [5]two_ops [4:3]op0 [2:1]op1 [0]unused
  // Operation code {is_write, data}: r0=00  r1=01  w0=10  w1=11
  function [7:0] elem(input [1:0] a, input [2:0] i);   // a = algorithm, i = step number
    case ({a, i})
      // ---- MATS+ (alg 0) ----
      {2'd0,3'd0}: elem = 8'b1_0_0_10_00_0;   // M0: either, (w0)
      {2'd0,3'd1}: elem = 8'b1_0_1_00_11_0;   // M1: up,     (r0, w1)
      {2'd0,3'd2}: elem = 8'b1_1_1_01_10_0;   // M2: down,   (r1, w0)
      // ---- March X (alg 1) = MATS+ + a final read ----
      {2'd1,3'd0}: elem = 8'b1_0_0_10_00_0;   // M0: either, (w0)
      {2'd1,3'd1}: elem = 8'b1_0_1_00_11_0;   // M1: up,     (r0, w1)
      {2'd1,3'd2}: elem = 8'b1_1_1_01_10_0;   // M2: down,   (r1, w0)
      {2'd1,3'd3}: elem = 8'b1_0_0_00_00_0;   // M3: either, (r0)        <- new
      // ---- March C- (alg 2) ----
      {2'd2,3'd0}: elem = 8'b1_0_0_10_00_0;   // M0: either, (w0)
      {2'd2,3'd1}: elem = 8'b1_0_1_00_11_0;   // M1: up,     (r0, w1)
      {2'd2,3'd2}: elem = 8'b1_0_1_01_10_0;   // M2: up,     (r1, w0)    <- new
      {2'd2,3'd3}: elem = 8'b1_1_1_00_11_0;   // M3: down,   (r0, w1)    <- new
      {2'd2,3'd4}: elem = 8'b1_1_1_01_10_0;   // M4: down,   (r1, w0)
      {2'd2,3'd5}: elem = 8'b1_0_0_00_00_0;   // M5: either, (r0)
      default:     elem = 8'b0;               // no more steps -> test finished
    endcase
  endfunction

  reg [1:0] state;      // which FSM state we are in
  reg [2:0] eidx;       // which March step: 0 = M0, 1 = M1, ... 5 = M5
  reg       k;          // which operation inside the step: 0 = first, 1 = second

  wire [7:0] cur  = elem(alg, eidx);                          // the current step's 8 bits
  wire [1:0] op   = k ? cur[2:1] : cur[4:3];             // the current operation
  wire       last = cur[6] ? (addr == 0) : (addr == LAST);  // at the last address of this sweep?

  assign we    = (state == S_RUN) & op[1];   // write only in RUN, when the op is a write
  assign wdata = op[0];                      // the data bit of the operation

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin                        // reset: clear everything
      state <= S_IDLE; eidx <= 0; k <= 0; addr <= 0;
      done <= 0; fail <= 0; fail_addr <= 0; fail_elem <= 0;
    end else case (state)

      S_IDLE: if (start) begin               // wait for start
        eidx <= 0; fail <= 0; done <= 0;
        state <= S_LOAD;
      end

      S_LOAD: if (!cur[7]) state <= S_DONE;  // no valid step left -> finished
              else begin                     // set the first address of this step
                addr  <= cur[6] ? LAST[AW-1:0] : {AW{1'b0}};   // down: start at 15, up: start at 0
                k     <= 0;
                state <= S_RUN;
              end

      S_RUN: begin
        // COMPARATOR: on a read, compare rdata with the expected bit
        if (!op[1] && rdata !== op[0] && !fail) begin
          fail <= 1; fail_addr <= addr; fail_elem <= eidx;
        end
        // ADVANCE: next operation, next address, or next step
        if (cur[5] && !k) k <= 1;            // step has a 2nd operation: do it next
        else begin
          k <= 0;
          if (last) begin                    // finished all 16 addresses of this step
            eidx  <= eidx + 1;
            state <= S_LOAD;
          end else
            addr <= cur[6] ? addr - 1 : addr + 1;   // ADDRESS COUNTER: down or up
        end
      end

      S_DONE: begin done <= 1; if (!start) state <= S_IDLE; end
    endcase
  end
endmodule