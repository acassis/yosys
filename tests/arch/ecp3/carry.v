// Everything "synth_lattice -family ecp3" puts on a CCU2C chain: a carry-in
// that is a signal, constant 1 (subtraction) or constant 0, the carry out of
// the last stage, and the carry into the last stage (signed comparison).
module top(input [7:0] a, input [7:0] b, input ci,
           output [8:0] sum, output [8:0] sumc, output [7:0] diff, output [6:0] inc,
           output ult, output slt, output uge, output sge);
	assign sum = a + b;
	assign sumc = a + b + ci;
	assign diff = a - b;
	assign inc = a[6:0] + 7'd1;
	assign ult = a < b;
	assign slt = $signed(a) < $signed(b);
	assign uge = a >= b;
	assign sge = $signed(a) >= $signed(b);
endmodule
