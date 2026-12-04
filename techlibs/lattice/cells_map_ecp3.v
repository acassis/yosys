// Technology mapping for "synth_lattice -family ecp3".
//
// The result is a netlist of Lattice Diamond primitives (FD1S3xx/FD1P3xx,
// LUT4, PFUMX, L6MUX21, INV), not of TRELLIS_* cells: Diamond is the only
// place-and-route tool for ECP3.

// ---------------------------------------
// Flip-flops.  Diamond's registers are rising-edge only; a falling-edge
// register is the same cell with an INV on CK.
module \$__ECP3_FF (input D, C, E, R, output Q);
	parameter CLKPOL = 1'b1;
	parameter HAS_E = 1'b0;
	parameter SR = "NONE";		// "NONE", "ASYNC" or "SYNC"
	parameter SRVAL = 1'b0;
	parameter _TECHMAP_WIREINIT_Q_ = 1'bx;
	wire _TECHMAP_REMOVEINIT_Q_ = 1'b1;

	wire CK;
	generate
		if (CLKPOL)
			assign CK = C;
		else
			INV clk_inv (.A(C), .Z(CK));

		if (SR == "ASYNC") begin
			if (HAS_E) begin
				if (SRVAL)
					FD1P3BX #(.GSR("DISABLED")) _TECHMAP_REPLACE_ (.D(D), .SP(E), .CK(CK), .PD(R), .Q(Q));
				else
					FD1P3DX #(.GSR("DISABLED")) _TECHMAP_REPLACE_ (.D(D), .SP(E), .CK(CK), .CD(R), .Q(Q));
			end else begin
				if (SRVAL)
					FD1S3BX #(.GSR("DISABLED")) _TECHMAP_REPLACE_ (.D(D), .CK(CK), .PD(R), .Q(Q));
				else
					FD1S3DX #(.GSR("DISABLED")) _TECHMAP_REPLACE_ (.D(D), .CK(CK), .CD(R), .Q(Q));
			end
		end else if (SR == "SYNC") begin
			if (HAS_E) begin
				if (SRVAL)
					FD1P3JX #(.GSR("DISABLED")) _TECHMAP_REPLACE_ (.D(D), .SP(E), .CK(CK), .PD(R), .Q(Q));
				else
					FD1P3IX #(.GSR("DISABLED")) _TECHMAP_REPLACE_ (.D(D), .SP(E), .CK(CK), .CD(R), .Q(Q));
			end else begin
				if (SRVAL)
					FD1S3JX #(.GSR("DISABLED")) _TECHMAP_REPLACE_ (.D(D), .CK(CK), .PD(R), .Q(Q));
				else
					FD1S3IX #(.GSR("DISABLED")) _TECHMAP_REPLACE_ (.D(D), .CK(CK), .CD(R), .Q(Q));
			end
		end else begin
			// No set/reset: the power-up value picks the cell.
			if (HAS_E) begin
				if (_TECHMAP_WIREINIT_Q_ === 1'b1)
					FD1P3AY #(.GSR("DISABLED")) _TECHMAP_REPLACE_ (.D(D), .SP(E), .CK(CK), .Q(Q));
				else
					FD1P3AX #(.GSR("DISABLED")) _TECHMAP_REPLACE_ (.D(D), .SP(E), .CK(CK), .Q(Q));
			end else begin
				if (_TECHMAP_WIREINIT_Q_ === 1'b1)
					FD1S3AY #(.GSR("DISABLED")) _TECHMAP_REPLACE_ (.D(D), .CK(CK), .Q(Q));
				else
					FD1S3AX #(.GSR("DISABLED")) _TECHMAP_REPLACE_ (.D(D), .CK(CK), .Q(Q));
			end
		end
	endgenerate
endmodule

module \$_DFF_N_ (input D, C, output Q); \$__ECP3_FF #(.CLKPOL(1'b0)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(1'b1), .R(1'b0), .Q(Q)); endmodule
module \$_DFFE_NP_ (input D, C, E, output Q); \$__ECP3_FF #(.CLKPOL(1'b0), .HAS_E(1'b1)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(E), .R(1'b0), .Q(Q)); endmodule
module \$_DFF_NP0_ (input D, C, R, output Q); \$__ECP3_FF #(.CLKPOL(1'b0), .SR("ASYNC"), .SRVAL(1'b0)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(1'b1), .R(R), .Q(Q)); endmodule
module \$_SDFF_NP0_ (input D, C, R, output Q); \$__ECP3_FF #(.CLKPOL(1'b0), .SR("SYNC"), .SRVAL(1'b0)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(1'b1), .R(R), .Q(Q)); endmodule
module \$_DFFE_NP0P_ (input D, C, E, R, output Q); \$__ECP3_FF #(.CLKPOL(1'b0), .HAS_E(1'b1), .SR("ASYNC"), .SRVAL(1'b0)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(E), .R(R), .Q(Q)); endmodule
module \$_SDFFE_NP0P_ (input D, C, E, R, output Q); \$__ECP3_FF #(.CLKPOL(1'b0), .HAS_E(1'b1), .SR("SYNC"), .SRVAL(1'b0)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(E), .R(R), .Q(Q)); endmodule
module \$_DFF_NP1_ (input D, C, R, output Q); \$__ECP3_FF #(.CLKPOL(1'b0), .SR("ASYNC"), .SRVAL(1'b1)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(1'b1), .R(R), .Q(Q)); endmodule
module \$_SDFF_NP1_ (input D, C, R, output Q); \$__ECP3_FF #(.CLKPOL(1'b0), .SR("SYNC"), .SRVAL(1'b1)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(1'b1), .R(R), .Q(Q)); endmodule
module \$_DFFE_NP1P_ (input D, C, E, R, output Q); \$__ECP3_FF #(.CLKPOL(1'b0), .HAS_E(1'b1), .SR("ASYNC"), .SRVAL(1'b1)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(E), .R(R), .Q(Q)); endmodule
module \$_SDFFE_NP1P_ (input D, C, E, R, output Q); \$__ECP3_FF #(.CLKPOL(1'b0), .HAS_E(1'b1), .SR("SYNC"), .SRVAL(1'b1)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(E), .R(R), .Q(Q)); endmodule
module \$_DFF_P_ (input D, C, output Q); \$__ECP3_FF #(.CLKPOL(1'b1)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(1'b1), .R(1'b0), .Q(Q)); endmodule
module \$_DFFE_PP_ (input D, C, E, output Q); \$__ECP3_FF #(.CLKPOL(1'b1), .HAS_E(1'b1)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(E), .R(1'b0), .Q(Q)); endmodule
module \$_DFF_PP0_ (input D, C, R, output Q); \$__ECP3_FF #(.CLKPOL(1'b1), .SR("ASYNC"), .SRVAL(1'b0)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(1'b1), .R(R), .Q(Q)); endmodule
module \$_SDFF_PP0_ (input D, C, R, output Q); \$__ECP3_FF #(.CLKPOL(1'b1), .SR("SYNC"), .SRVAL(1'b0)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(1'b1), .R(R), .Q(Q)); endmodule
module \$_DFFE_PP0P_ (input D, C, E, R, output Q); \$__ECP3_FF #(.CLKPOL(1'b1), .HAS_E(1'b1), .SR("ASYNC"), .SRVAL(1'b0)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(E), .R(R), .Q(Q)); endmodule
module \$_SDFFE_PP0P_ (input D, C, E, R, output Q); \$__ECP3_FF #(.CLKPOL(1'b1), .HAS_E(1'b1), .SR("SYNC"), .SRVAL(1'b0)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(E), .R(R), .Q(Q)); endmodule
module \$_DFF_PP1_ (input D, C, R, output Q); \$__ECP3_FF #(.CLKPOL(1'b1), .SR("ASYNC"), .SRVAL(1'b1)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(1'b1), .R(R), .Q(Q)); endmodule
module \$_SDFF_PP1_ (input D, C, R, output Q); \$__ECP3_FF #(.CLKPOL(1'b1), .SR("SYNC"), .SRVAL(1'b1)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(1'b1), .R(R), .Q(Q)); endmodule
module \$_DFFE_PP1P_ (input D, C, E, R, output Q); \$__ECP3_FF #(.CLKPOL(1'b1), .HAS_E(1'b1), .SR("ASYNC"), .SRVAL(1'b1)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(E), .R(R), .Q(Q)); endmodule
module \$_SDFFE_PP1P_ (input D, C, E, R, output Q); \$__ECP3_FF #(.CLKPOL(1'b1), .HAS_E(1'b1), .SR("SYNC"), .SRVAL(1'b1)) _TECHMAP_REPLACE_ (.D(D), .C(C), .E(E), .R(R), .Q(Q)); endmodule

// ---------------------------------------
// LUTs.  Diamond's EDIF reader takes the function of a LUT4 from the
// "lut_function" property, a sum-of-products string over the pins that are
// used, and ignores INIT.  Both are written so that the netlist also
// simulates with cells_sim_ecp3.v.  Unused LUT4 pins are left unconnected.

// LUT4 with all four inputs in use.
module \$__ECP3_LUT4 (input A, B, C, D, output Z);
	parameter [15:0] INIT = 16'h0000;
	LUT4 #(.INIT(INIT), .lut_function($sformatf("(0%s%s%s%s%s%s%s%s%s%s%s%s%s%s%s%s)",
		INIT[0] ? "+!D !C !B !A" : "",
		INIT[1] ? "+!D !C !B A" : "",
		INIT[2] ? "+!D !C B !A" : "",
		INIT[3] ? "+!D !C B A" : "",
		INIT[4] ? "+!D C !B !A" : "",
		INIT[5] ? "+!D C !B A" : "",
		INIT[6] ? "+!D C B !A" : "",
		INIT[7] ? "+!D C B A" : "",
		INIT[8] ? "+D !C !B !A" : "",
		INIT[9] ? "+D !C !B A" : "",
		INIT[10] ? "+D !C B !A" : "",
		INIT[11] ? "+D !C B A" : "",
		INIT[12] ? "+D C !B !A" : "",
		INIT[13] ? "+D C !B A" : "",
		INIT[14] ? "+D C B !A" : "",
		INIT[15] ? "+D C B A" : ""))) _TECHMAP_REPLACE_ (.A(A), .B(B), .C(C), .D(D), .Z(Z));
endmodule

// A LUT4 instantiated by the user with only INIT set.
module LUT4 (input A, B, C, D, output Z);
	parameter [15:0] INIT = 16'h0000;
	parameter lut_function = "";
	wire _TECHMAP_FAIL_ = lut_function != "";
	\$__ECP3_LUT4 #(.INIT(INIT)) _TECHMAP_REPLACE_ (.A(A), .B(B), .C(C), .D(D), .Z(Z));
endmodule

`ifndef NO_LUT
module \$lut (A, Y);
	parameter WIDTH = 0;
	parameter LUT = 0;

	(* force_downto *)
	input [WIDTH-1:0] A;
	output Y;

	generate
		if (WIDTH == 1) begin
			localparam [15:0] INIT = {{8{LUT[1]}}, {8{LUT[0]}}};
			LUT4 #(.INIT(INIT), .lut_function($sformatf("(0%s%s)",
		LUT[0] ? "+!D" : "",
		LUT[1] ? "+D" : ""))) _TECHMAP_REPLACE_ (.Z(Y),
				.D(A[0]));
		end else
		if (WIDTH == 2) begin
			localparam [15:0] INIT = {{4{LUT[3]}}, {4{LUT[2]}}, {4{LUT[1]}}, {4{LUT[0]}}};
			LUT4 #(.INIT(INIT), .lut_function($sformatf("(0%s%s%s%s)",
		LUT[0] ? "+!D !C" : "",
		LUT[1] ? "+!D C" : "",
		LUT[2] ? "+D !C" : "",
		LUT[3] ? "+D C" : ""))) _TECHMAP_REPLACE_ (.Z(Y),
				.C(A[0]), .D(A[1]));
		end else
		if (WIDTH == 3) begin
			localparam [15:0] INIT = {{2{LUT[7]}}, {2{LUT[6]}}, {2{LUT[5]}}, {2{LUT[4]}}, {2{LUT[3]}}, {2{LUT[2]}}, {2{LUT[1]}}, {2{LUT[0]}}};
			LUT4 #(.INIT(INIT), .lut_function($sformatf("(0%s%s%s%s%s%s%s%s)",
		LUT[0] ? "+!D !C !B" : "",
		LUT[1] ? "+!D !C B" : "",
		LUT[2] ? "+!D C !B" : "",
		LUT[3] ? "+!D C B" : "",
		LUT[4] ? "+D !C !B" : "",
		LUT[5] ? "+D !C B" : "",
		LUT[6] ? "+D C !B" : "",
		LUT[7] ? "+D C B" : ""))) _TECHMAP_REPLACE_ (.Z(Y),
				.B(A[0]), .C(A[1]), .D(A[2]));
		end else
		if (WIDTH == 4) begin
			\$__ECP3_LUT4 #(.INIT(LUT)) _TECHMAP_REPLACE_ (.Z(Y),
				.A(A[0]), .B(A[1]), .C(A[2]), .D(A[3]));
		`ifndef NO_PFUMUX
		end else
		if (WIDTH == 5) begin
			wire f0, f1;
			\$__ECP3_LUT4 #(.INIT(LUT[15: 0])) lut0 (.Z(f0),
				.A(A[0]), .B(A[1]), .C(A[2]), .D(A[3]));
			\$__ECP3_LUT4 #(.INIT(LUT[31:16])) lut1 (.Z(f1),
				.A(A[0]), .B(A[1]), .C(A[2]), .D(A[3]));
			PFUMX mux5(.ALUT(f1), .BLUT(f0), .C0(A[4]), .Z(Y));
		end else
		if (WIDTH == 6) begin
			wire f0, f1, f2, f3, g0, g1;
			\$__ECP3_LUT4 #(.INIT(LUT[15: 0])) lut0 (.Z(f0),
				.A(A[0]), .B(A[1]), .C(A[2]), .D(A[3]));
			\$__ECP3_LUT4 #(.INIT(LUT[31:16])) lut1 (.Z(f1),
				.A(A[0]), .B(A[1]), .C(A[2]), .D(A[3]));

			\$__ECP3_LUT4 #(.INIT(LUT[47:32])) lut2 (.Z(f2),
				.A(A[0]), .B(A[1]), .C(A[2]), .D(A[3]));
			\$__ECP3_LUT4 #(.INIT(LUT[63:48])) lut3 (.Z(f3),
				.A(A[0]), .B(A[1]), .C(A[2]), .D(A[3]));

			PFUMX mux50(.ALUT(f1), .BLUT(f0), .C0(A[4]), .Z(g0));
			PFUMX mux51(.ALUT(f3), .BLUT(f2), .C0(A[4]), .Z(g1));
			L6MUX21 mux6 (.D0(g0), .D1(g1), .SD(A[5]), .Z(Y));
		end else
		if (WIDTH == 7) begin
			wire f0, f1, f2, f3, f4, f5, f6, f7, g0, g1, g2, g3, h0, h1;
			\$__ECP3_LUT4 #(.INIT(LUT[15: 0])) lut0 (.Z(f0),
				.A(A[0]), .B(A[1]), .C(A[2]), .D(A[3]));
			\$__ECP3_LUT4 #(.INIT(LUT[31:16])) lut1 (.Z(f1),
				.A(A[0]), .B(A[1]), .C(A[2]), .D(A[3]));

			\$__ECP3_LUT4 #(.INIT(LUT[47:32])) lut2 (.Z(f2),
				.A(A[0]), .B(A[1]), .C(A[2]), .D(A[3]));
			\$__ECP3_LUT4 #(.INIT(LUT[63:48])) lut3 (.Z(f3),
				.A(A[0]), .B(A[1]), .C(A[2]), .D(A[3]));

			\$__ECP3_LUT4 #(.INIT(LUT[79:64])) lut4 (.Z(f4),
				.A(A[0]), .B(A[1]), .C(A[2]), .D(A[3]));
			\$__ECP3_LUT4 #(.INIT(LUT[95:80])) lut5 (.Z(f5),
				.A(A[0]), .B(A[1]), .C(A[2]), .D(A[3]));

			\$__ECP3_LUT4 #(.INIT(LUT[111: 96])) lut6 (.Z(f6),
				.A(A[0]), .B(A[1]), .C(A[2]), .D(A[3]));
			\$__ECP3_LUT4 #(.INIT(LUT[127:112])) lut7 (.Z(f7),
				.A(A[0]), .B(A[1]), .C(A[2]), .D(A[3]));

			PFUMX mux50(.ALUT(f1), .BLUT(f0), .C0(A[4]), .Z(g0));
			PFUMX mux51(.ALUT(f3), .BLUT(f2), .C0(A[4]), .Z(g1));
			PFUMX mux52(.ALUT(f5), .BLUT(f4), .C0(A[4]), .Z(g2));
			PFUMX mux53(.ALUT(f7), .BLUT(f6), .C0(A[4]), .Z(g3));
			L6MUX21 mux60 (.D0(g0), .D1(g1), .SD(A[5]), .Z(h0));
			L6MUX21 mux61 (.D0(g2), .D1(g3), .SD(A[5]), .Z(h1));
			L6MUX21 mux7  (.D0(h0), .D1(h1), .SD(A[6]), .Z(Y));
		`endif
		end else begin
			wire _TECHMAP_FAIL_ = 1;
		end
	endgenerate
endmodule
`endif
