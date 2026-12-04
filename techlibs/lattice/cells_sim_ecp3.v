// Simulation models for the LatticeECP3 primitives that
// "synth_lattice -family ecp3" generates or accepts.
//
// There is no open place-and-route flow for ECP3, so the netlist written by
// this family is meant for Lattice Diamond (edif2ngd/ngdbuild/map/par).  For
// that reason only vendor primitives appear here; there are no TRELLIS_*
// cells.  Port and parameter names follow Diamond's
// cae_library/synthesis/verilog/ecp3.v; the models themselves are written for
// Yosys and are not derived from Lattice's simulation sources.
//
// The specify delays are the ECP5 numbers used elsewhere in this directory.
// They only give ABC9 a relative cost model; they are not ECP3 timing.

// Diamond's EDIF reader wants LUT, carry and RAM contents as "0x..." strings,
// Verilog users write them as numbers.  The models accept both.
`define ECP3_INIT_FUNCS \
	function [3:0] ecp3_hexdigit; \
		input [7:0] c; \
		begin \
			if (c >= "0" && c <= "9") \
				ecp3_hexdigit = c - "0"; \
			else if (c >= "a" && c <= "f") \
				ecp3_hexdigit = c - "a" + 10; \
			else if (c >= "A" && c <= "F") \
				ecp3_hexdigit = c - "A" + 10; \
			else \
				ecp3_hexdigit = 4'h0; \
		end \
	endfunction \
	function [15:0] ecp3_init16; \
		input [47:0] v; \
		integer i; \
		begin \
			if (v[47:32] == "0x" || v[47:32] == "0X") \
				for (i = 0; i < 4; i = i + 1) \
					ecp3_init16[4*i +: 4] = ecp3_hexdigit(v[8*i +: 8]); \
			else \
				ecp3_init16 = v[15:0]; \
		end \
	endfunction \
	function [63:0] ecp3_init64; \
		input [143:0] v; \
		integer i; \
		begin \
			if (v[143:128] == "0x" || v[143:128] == "0X") \
				for (i = 0; i < 16; i = i + 1) \
					ecp3_init64[4*i +: 4] = ecp3_hexdigit(v[8*i +: 8]); \
			else \
				ecp3_init64 = v[63:0]; \
		end \
	endfunction

// ---------------------------------------
// LUT4.  INIT is what Yosys uses; lut_function is the same truth table as a
// sum-of-products string, which is the only form Diamond's EDIF reader
// accepts for a LUT4 (it ignores INIT).  synth_lattice fills in both.
(* abc9_lut=1, lib_whitebox *)
module LUT4(input A, B, C, D, output Z);
	parameter [15:0] INIT = 16'h0000;
	parameter lut_function = "";
	wire [7:0] s3 = D ?     INIT[15:8] :     INIT[7:0];
	wire [3:0] s2 = C ?       s3[ 7:4] :       s3[3:0];
	wire [1:0] s1 = B ?       s2[ 3:2] :       s2[1:0];
	assign Z =      A ?          s1[1] :         s1[0];
	specify
		(A => Z) = 141;
		(B => Z) = 275;
		(C => Z) = 379;
		(D => Z) = 379;
	endspecify
endmodule

// Placeholders for ABC9 to extract the area/delay cost of wide LUTs built
// from LUT4s, PFUMX and L6MUX21.  Not intended to be instantiated.
(* abc9_lut=2 *)
module \$__ABC9_LUT5 (input M0, D, C, B, A, output Z);
	specify
		(M0 => Z) = 151;
		(D => Z) = 239;
		(C => Z) = 373;
		(B => Z) = 477;
		(A => Z) = 477;
	endspecify
endmodule

(* abc9_lut=4 *)
module \$__ABC9_LUT6 (input M1, M0, D, C, B, A, output Z);
	specify
		(M1 => Z) = 148;
		(M0 => Z) = 292;
		(D => Z) = 380;
		(C => Z) = 514;
		(B => Z) = 618;
		(A => Z) = 618;
	endspecify
endmodule

(* abc9_lut=8 *)
module \$__ABC9_LUT7 (input M2, M1, M0, D, C, B, A, output Z);
	specify
		(M2 => Z) = 148;
		(M1 => Z) = 289;
		(M0 => Z) = 433;
		(D => Z) = 521;
		(C => Z) = 655;
		(B => Z) = 759;
		(A => Z) = 759;
	endspecify
endmodule

// ---------------------------------------
(* abc9_box, lib_whitebox *)
module PFUMX (input ALUT, BLUT, C0, output Z);
	assign Z = C0 ? ALUT : BLUT;
	specify
		(ALUT => Z) = 98;
		(BLUT => Z) = 98;
		(C0 => Z) = 151;
	endspecify
endmodule

(* abc9_box, lib_whitebox *)
module L6MUX21 (input D0, D1, SD, output Z);
	assign Z = SD ? D1 : D0;
	specify
		(D0 => Z) = 140;
		(D1 => Z) = 141;
		(SD => Z) = 148;
	endspecify
endmodule

// ---------------------------------------
// Two-bit carry cell.  Same function as the ECP5 CCU2C: for each half,
// prop = LUT4(INITn; A,B,C,D), gen = LUT2(INITn[3:0]; A,B),
// S = prop ^ cin, cout = prop ? cin : gen.  INJECT1_n = "YES" cuts the chain.
(* abc9_box, lib_whitebox *)
module CCU2C(
	(* abc9_carry *)
	input  CIN,
	input  A0, B0, C0, D0, A1, B1, C1, D1,
	output S0, S1,
	(* abc9_carry *)
	output COUT
);
	parameter INIT0 = 16'h0000;
	parameter INIT1 = 16'h0000;
	parameter INJECT1_0 = "YES";
	parameter INJECT1_1 = "YES";

	`ECP3_INIT_FUNCS
	localparam [15:0] I0 = ecp3_init16(INIT0);
	localparam [15:0] I1 = ecp3_init16(INIT1);

	// First half
	wire [7:0] p0_s3 = D0 ? I0[15:8] : I0[7:0];
	wire [3:0] p0_s2 = C0 ? p0_s3[7:4] : p0_s3[3:0];
	wire [1:0] p0_s1 = B0 ? p0_s2[3:2] : p0_s2[1:0];
	wire prop_0 = A0 ? p0_s1[1] : p0_s1[0];
	wire [1:0] g0_s1 = B0 ? I0[3:2] : I0[1:0];
	wire lut2_0 = A0 ? g0_s1[1] : g0_s1[0];

	wire gated_cin_0 = (INJECT1_0 == "YES") ? 1'b0 : CIN;
	assign S0 = prop_0 ^ gated_cin_0;
	wire gated_lut2_0 = (INJECT1_0 == "YES") ? 1'b0 : lut2_0;
	wire cout_0 = (~prop_0 & gated_lut2_0) | (prop_0 & CIN);

	// Second half
	wire [7:0] p1_s3 = D1 ? I1[15:8] : I1[7:0];
	wire [3:0] p1_s2 = C1 ? p1_s3[7:4] : p1_s3[3:0];
	wire [1:0] p1_s1 = B1 ? p1_s2[3:2] : p1_s2[1:0];
	wire prop_1 = A1 ? p1_s1[1] : p1_s1[0];
	wire [1:0] g1_s1 = B1 ? I1[3:2] : I1[1:0];
	wire lut2_1 = A1 ? g1_s1[1] : g1_s1[0];

	wire gated_cin_1 = (INJECT1_1 == "YES") ? 1'b0 : cout_0;
	assign S1 = prop_1 ^ gated_cin_1;
	wire gated_lut2_1 = (INJECT1_1 == "YES") ? 1'b0 : lut2_1;
	assign COUT = (~prop_1 & gated_lut2_1) | (prop_1 & cout_0);

	specify
		(A0 => S0) = 379;
		(B0 => S0) = 379;
		(C0 => S0) = 275;
		(D0 => S0) = 141;
		(CIN => S0) = 257;
		(A0 => S1) = 630;
		(B0 => S1) = 630;
		(C0 => S1) = 526;
		(D0 => S1) = 392;
		(A1 => S1) = 379;
		(B1 => S1) = 379;
		(C1 => S1) = 275;
		(D1 => S1) = 141;
		(CIN => S1) = 273;
		(A0 => COUT) = 516;
		(B0 => COUT) = 516;
		(C0 => COUT) = 412;
		(D0 => COUT) = 278;
		(A1 => COUT) = 516;
		(B1 => COUT) = 516;
		(C1 => COUT) = 412;
		(D1 => COUT) = 278;
		(CIN => COUT) = 43;
	endspecify
endmodule

// ---------------------------------------
// Flip-flops.  All are rising-edge; an INV on CK gives a falling-edge
// register (Diamond's mapper folds it into the slice clock mux).
//   FD1S3xx: no clock enable       FD1P3xx: SP = clock enable
//   AX: no reset, powers up 0      AY: no reset, powers up 1
//   BX: async preset (PD)          DX: async clear (CD)
//   JX: sync preset (PD)           IX: sync clear (CD), both override SP
// GSR = "ENABLED" additionally connects the register to the global
// set/reset net, which this model does not have.
module FD1S3AX(input D, CK, output reg Q);
	parameter GSR = "ENABLED";
	initial Q = 1'b0;
	always @(posedge CK)
		Q <= D;
endmodule

module FD1S3AY(input D, CK, output reg Q);
	parameter GSR = "ENABLED";
	initial Q = 1'b1;
	always @(posedge CK)
		Q <= D;
endmodule

module FD1S3BX(input D, CK, PD, output reg Q);
	parameter GSR = "ENABLED";
	initial Q = 1'b1;
	always @(posedge CK or posedge PD)
		if (PD)
			Q <= 1'b1;
		else
			Q <= D;
endmodule

module FD1S3DX(input D, CK, CD, output reg Q);
	parameter GSR = "ENABLED";
	initial Q = 1'b0;
	always @(posedge CK or posedge CD)
		if (CD)
			Q <= 1'b0;
		else
			Q <= D;
endmodule

module FD1S3IX(input D, CK, CD, output reg Q);
	parameter GSR = "ENABLED";
	initial Q = 1'b0;
	always @(posedge CK)
		if (CD)
			Q <= 1'b0;
		else
			Q <= D;
endmodule

module FD1S3JX(input D, CK, PD, output reg Q);
	parameter GSR = "ENABLED";
	initial Q = 1'b1;
	always @(posedge CK)
		if (PD)
			Q <= 1'b1;
		else
			Q <= D;
endmodule

module FD1P3AX(input D, SP, CK, output reg Q);
	parameter GSR = "ENABLED";
	initial Q = 1'b0;
	always @(posedge CK)
		if (SP)
			Q <= D;
endmodule

module FD1P3AY(input D, SP, CK, output reg Q);
	parameter GSR = "ENABLED";
	initial Q = 1'b1;
	always @(posedge CK)
		if (SP)
			Q <= D;
endmodule

module FD1P3BX(input D, SP, CK, PD, output reg Q);
	parameter GSR = "ENABLED";
	initial Q = 1'b1;
	always @(posedge CK or posedge PD)
		if (PD)
			Q <= 1'b1;
		else if (SP)
			Q <= D;
endmodule

module FD1P3DX(input D, SP, CK, CD, output reg Q);
	parameter GSR = "ENABLED";
	initial Q = 1'b0;
	always @(posedge CK or posedge CD)
		if (CD)
			Q <= 1'b0;
		else if (SP)
			Q <= D;
endmodule

module FD1P3IX(input D, SP, CK, CD, output reg Q);
	parameter GSR = "ENABLED";
	initial Q = 1'b0;
	always @(posedge CK)
		if (CD)
			Q <= 1'b0;
		else if (SP)
			Q <= D;
endmodule

module FD1P3JX(input D, SP, CK, PD, output reg Q);
	parameter GSR = "ENABLED";
	initial Q = 1'b1;
	always @(posedge CK)
		if (PD)
			Q <= 1'b1;
		else if (SP)
			Q <= D;
endmodule

// ---------------------------------------
// 16x4 distributed RAM: synchronous write, asynchronous read.
module DPR16X4C(
	input DI3, DI2, DI1, DI0,
	input WAD3, WAD2, WAD1, WAD0,
	input WRE, WCK,
	input RAD3, RAD2, RAD1, RAD0,
	output DO3, DO2, DO1, DO0
);
	parameter initval = "0x0000000000000000";

	`ECP3_INIT_FUNCS
	localparam [63:0] IV = ecp3_init64(initval);

	reg [3:0] mem [15:0];
	integer i;
	initial begin
		for (i = 0; i < 16; i = i + 1)
			mem[i] = IV[4*i +: 4];
	end

	always @(posedge WCK)
		if (WRE)
			mem[{WAD3, WAD2, WAD1, WAD0}] <= {DI3, DI2, DI1, DI0};

	assign {DO3, DO2, DO1, DO0} = mem[{RAD3, RAD2, RAD1, RAD0}];
endmodule

// ---------------------------------------
// Constants and inverter
module VHI(output Z);
	assign Z = 1'b1;
endmodule

module VLO(output Z);
	assign Z = 1'b0;
endmodule

// Not a whitebox on purpose: the INV that makes a falling-edge clock must
// stay an INV and not be turned into a LUT by ABC9.
module INV(input A, output Z);
	assign Z = !A;
endmodule

// ---------------------------------------
// I/O buffers.  T = 1 disables the output driver.
module IB((* iopad_external_pin *) input I, output O);
	assign O = I;
endmodule

module IBPU((* iopad_external_pin *) input I, output O);
	assign O = I;
endmodule

module IBPD((* iopad_external_pin *) input I, output O);
	assign O = I;
endmodule

module OB(input I, (* iopad_external_pin *) output O);
	assign O = I;
endmodule

module OBZ(input I, T, (* iopad_external_pin *) output O);
	assign O = T ? 1'bz : I;
endmodule

module OBZPU(input I, T, (* iopad_external_pin *) output O);
	assign O = T ? 1'bz : I;
endmodule

module BB(input I, T, output O, (* iopad_external_pin *) inout B);
	assign B = T ? 1'bz : I;
	assign O = B;
endmodule

module BBPU(input I, T, output O, (* iopad_external_pin *) inout B);
	assign B = T ? 1'bz : I;
	assign O = B;
endmodule

module BBPD(input I, T, output O, (* iopad_external_pin *) inout B);
	assign B = T ? 1'bz : I;
	assign O = B;
endmodule

`undef ECP3_INIT_FUNCS
