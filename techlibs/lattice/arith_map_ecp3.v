/*
 *  yosys -- Yosys Open SYnthesis Suite
 *
 *  Copyright (C) 2012  Claire Xenia Wolf <claire@yosyshq.com>
 *  Copyright (C) 2018  gatecat <gatecat@ds0.me>
 *
 *  Permission to use, copy, modify, and/or distribute this software for any
 *  purpose with or without fee is hereby granted, provided that the above
 *  copyright notice and this permission notice appear in all copies.
 *
 *  THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
 *  WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
 *  MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
 *  ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
 *  WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
 *  ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
 *  OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
 *
 */

// Carry chains for LatticeECP3, as Diamond's "map" accepts them.
//
// ECP3 has no path between the carry chain and the general routing, and map
// refuses a netlist that needs one:
//   - COUT of a CCU2C may drive nothing but the CIN of the next CCU2C
//   - the CIN of the first CCU2C of a chain may not be driven by a signal or
//     by constant 1
// map does take constant 0 there, but then leaves the pin open, and Diamond's
// simulation model of the mapped slice gives X for a first stage that uses
// its carry-in.
// Therefore:
//   - the chain starts with a stage that ignores CIN and generates the
//     carry-in from its LUT inputs (A = B = CI)
//   - the chain is one stage longer than the adder, and that stage (all LUT
//     inputs 0) puts the last carry on its sum output
//   - the other carries are recovered from the sum: C[i] = Y[i] ^ A[i] ^ B[i]
// Every stage uses the full adder INIT 0x96AA (with D = 1 the sum is
// A ^ B ^ C ^ CIN and the carry is CIN if A ^ B ^ C, else A), given as a
// string because that is the only form Diamond's EDIF reader takes.

(* techmap_celltype = "$alu" *)
module _80_ecp3_alu (A, B, CI, BI, X, Y, CO);
	parameter A_SIGNED = 0;
	parameter B_SIGNED = 0;
	parameter A_WIDTH = 1;
	parameter B_WIDTH = 1;
	parameter Y_WIDTH = 1;

	(* force_downto *)
	input [A_WIDTH-1:0] A;
	(* force_downto *)
	input [B_WIDTH-1:0] B;
	(* force_downto *)
	output [Y_WIDTH-1:0] X, Y;

	input CI, BI;
	(* force_downto *)
	output [Y_WIDTH-1:0] CO;

	wire _TECHMAP_FAIL_ = Y_WIDTH <= 4;

	(* force_downto *)
	wire [Y_WIDTH-1:0] A_buf, B_buf;
	\$pos #(.A_SIGNED(A_SIGNED), .A_WIDTH(A_WIDTH), .Y_WIDTH(Y_WIDTH)) A_conv (.A(A), .Y(A_buf));
	\$pos #(.A_SIGNED(B_SIGNED), .A_WIDTH(B_WIDTH), .Y_WIDTH(Y_WIDTH)) B_conv (.A(B), .Y(B_buf));

	(* force_downto *)
	wire [Y_WIDTH-1:0] BB = BI ? ~B_buf : B_buf;

	// stages: carry-in, sum bits, last carry, [padding to a full CCU2C]
	localparam CELLS = (Y_WIDTH + 3) / 2;
	localparam STAGES = CELLS * 2;

	// LUT inputs A, B, C and sum output of every stage; unused stages get 0
	(* force_downto *)
	wire [STAGES-1:0] SA = {A_buf, CI};
	(* force_downto *)
	wire [STAGES-1:0] SB = {B_buf, CI};
	(* force_downto *)
	wire [STAGES-1:0] SC = {{Y_WIDTH{BI}}, 1'b0};
	(* force_downto *)
	wire [STAGES-1:0] SS;
	(* force_downto *)
	wire [CELLS:0] FC;
	assign FC[0] = 1'b0;

	genvar i;
	generate for (i = 0; i < CELLS; i = i + 1) begin:slice
		CCU2C #(
			.INIT0("0x96AA"),
			.INIT1("0x96AA"),
			.INJECT1_0("NO"),
			.INJECT1_1("NO")
		) ccu2c_i (
			.CIN(FC[i]),
			.A0(SA[2*i]), .B0(SB[2*i]), .C0(SC[2*i]), .D0(1'b1),
			.A1(SA[2*i+1]), .B1(SB[2*i+1]), .C1(SC[2*i+1]), .D1(1'b1),
			.S0(SS[2*i]), .S1(SS[2*i+1]),
			.COUT(FC[i+1])
		);
	end endgenerate

	generate for (i = 0; i < Y_WIDTH; i = i + 1) begin:bits
		assign Y[i] = SS[i+1];
		if (i == Y_WIDTH-1)
			assign CO[i] = SS[i+2];
		else
			assign CO[i] = SS[i+2] ^ A_buf[i+1] ^ BB[i+1];
	end endgenerate

	assign X = A_buf ^ BB;
endmodule
