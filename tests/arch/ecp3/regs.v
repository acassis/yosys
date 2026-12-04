// One module per LatticeECP3 register primitive that synth_lattice -family ecp3 infers.
module r_ax(input clk, d, e, r, output q);
	reg q = 1'b0;
	always @(posedge clk) q <= d;
endmodule

module r_ay(input clk, d, e, r, output q);
	reg q = 1'b1;
	always @(posedge clk) q <= d;
endmodule

module r_bx(input clk, d, e, r, output q);
	reg q;
	always @(posedge clk or posedge r) if (r) q <= 1'b1; else q <= d;
endmodule

module r_dx(input clk, d, e, r, output q);
	reg q;
	always @(posedge clk or posedge r) if (r) q <= 1'b0; else q <= d;
endmodule

module r_ix(input clk, d, e, r, output q);
	reg q;
	always @(posedge clk) if (r) q <= 1'b0; else q <= d;
endmodule

module r_jx(input clk, d, e, r, output q);
	reg q;
	always @(posedge clk) if (r) q <= 1'b1; else q <= d;
endmodule

module e_ax(input clk, d, e, r, output q);
	reg q = 1'b0;
	always @(posedge clk) if (e) q <= d;
endmodule

module e_ay(input clk, d, e, r, output q);
	reg q = 1'b1;
	always @(posedge clk) if (e) q <= d;
endmodule

module e_bx(input clk, d, e, r, output q);
	reg q;
	always @(posedge clk or posedge r) if (r) q <= 1'b1; else if (e) q <= d;
endmodule

module e_dx(input clk, d, e, r, output q);
	reg q;
	always @(posedge clk or posedge r) if (r) q <= 1'b0; else if (e) q <= d;
endmodule

module e_ix(input clk, d, e, r, output q);
	reg q;
	always @(posedge clk) if (r) q <= 1'b0; else if (e) q <= d;
endmodule

module e_jx(input clk, d, e, r, output q);
	reg q;
	always @(posedge clk) if (r) q <= 1'b1; else if (e) q <= d;
endmodule

module n_ax(input clk, d, e, r, output q);
	reg q = 1'b0;
	always @(negedge clk) q <= d;
endmodule

module n_dx(input clk, d, e, r, output q);
	reg q;
	always @(negedge clk or posedge r) if (r) q <= 1'b0; else if (e) q <= d;
endmodule

module n_jx(input clk, d, e, r, output q);
	reg q;
	always @(negedge clk) if (r) q <= 1'b1; else if (e) q <= d;
endmodule
