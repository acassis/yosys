module $__ECP3_DPR16X4_(...);

parameter INIT = 64'b0;
parameter PORT_W_CLK_POL = 1;

input PORT_W_CLK;
input [3:0] PORT_W_ADDR;
input [3:0] PORT_W_WR_DATA;
input PORT_W_WR_EN;

input [3:0] PORT_R_ADDR;
output [3:0] PORT_R_RD_DATA;

// DPR16X4C writes on the rising edge of WCK.
wire WCK;
generate
	if (PORT_W_CLK_POL)
		assign WCK = PORT_W_CLK;
	else
		INV wck_inv (.A(PORT_W_CLK), .Z(WCK));
endgenerate

DPR16X4C #(
	.initval($sformatf("0x%016x", INIT))
) _TECHMAP_REPLACE_ (
	.RAD3(PORT_R_ADDR[3]), .RAD2(PORT_R_ADDR[2]), .RAD1(PORT_R_ADDR[1]), .RAD0(PORT_R_ADDR[0]),
	.DO3(PORT_R_RD_DATA[3]), .DO2(PORT_R_RD_DATA[2]), .DO1(PORT_R_RD_DATA[1]), .DO0(PORT_R_RD_DATA[0]),

	.WAD3(PORT_W_ADDR[3]), .WAD2(PORT_W_ADDR[2]), .WAD1(PORT_W_ADDR[1]), .WAD0(PORT_W_ADDR[0]),
	.DI3(PORT_W_WR_DATA[3]), .DI2(PORT_W_WR_DATA[2]), .DI1(PORT_W_WR_DATA[1]), .DI0(PORT_W_WR_DATA[0]),
	.WCK(WCK),
	.WRE(PORT_W_WR_EN)
);

endmodule
