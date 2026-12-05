// STEP 1: a simple, fault-free 16 x 1 SRAM
module sram #(parameter AW = 4) (       // AW = address width: 4 bits -> 16 cells
  input  wire          clk,             // clock
  input  wire          we,              // write enable: 1 = write, 0 = read
  input  wire          wdata,           // data to write (1 bit)
  input  wire [AW-1:0] addr,            // which cell (0 to 15)
  output wire          rdata            // data read out (1 bit)
);
  reg mem_cell [0:(1<<AW)-1];           // the storage: 16 cells of 1 bit each

  always @(posedge clk)                 // WRITE: happens on the rising clock edge
    if (we) mem_cell[addr] <= wdata;

  assign rdata = mem_cell[addr];        // READ: the cell's value appears immediately
endmodule