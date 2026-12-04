#!/usr/bin/env python3
"""Compare cells_sim_ecp3.v against Lattice Diamond's own ECP3 simulation
models with Icarus Verilog.

    python3 test_diamond_ecp3.py [diamond_dir]

diamond_dir defaults to /usr/local/diamond/3.12/.  Diamond's models are only
read at run time (iverilog -y); nothing from them is copied.

Covered: LUT4, PFUMX, L6MUX21, INV, CCU2C (numeric and "0x...." INITs, all
INJECT1 combinations), the twelve FD1S3xx/FD1P3xx registers and DPR16X4C.
"""

import os
import random
import re
import subprocess
import sys

diamond = sys.argv[1] if len(sys.argv) > 1 else "/usr/local/diamond/3.12/"
gold_dir = os.path.join(diamond, "cae_library/simulation/verilog/ecp3")
if not os.path.isdir(gold_dir):
    sys.exit("%s is not a directory" % gold_dir)

here = os.path.dirname(os.path.abspath(__file__))
work = os.path.join(here, "work_ecp3")
os.makedirs(work, exist_ok=True)

# Our models, with every module renamed to <name>_gate.
with open(os.path.join(here, "..", "cells_sim_ecp3.v")) as f:
    src = f.read()
src = re.sub(r"^module\s+(\\?[A-Za-z0-9_$]+)", lambda m: "module %s_gate" % m.group(1), src, flags=re.M)
with open(os.path.join(work, "cells_gate.v"), "w") as f:
    f.write(src)

random.seed(1)
tb = []
p = tb.append

p("`timescale 1ns/1ps")
p("module testbench;")
p("reg pur = 0;")
p("// Needed by Diamond's register models")
p("GSR GSR_INST (.GSR(1'b1));")
p("PUR PUR_INST (.PUR(pur));")
p("integer errors = 0;")
p("integer i;")
p("reg [8:0] c = 0;      // combinational stimulus")
p("reg clk = 0, rst = 0, cen = 0, d = 0;")
p("reg [3:0] wad = 0, rad = 0, di = 0; reg wre = 0;")

checks_comb = []
checks_seq = []


def comb(name, sig_gold, sig_gate):
    checks_comb.append((name, sig_gold, sig_gate))


def seq(name, sig_gold, sig_gate):
    checks_seq.append((name, sig_gold, sig_gate))


# LUT4: Diamond's parameter is "init", ours is "INIT".
for n in range(24):
    init = random.getrandbits(16)
    p("wire lut%d_gold, lut%d_gate;" % (n, n))
    p("LUT4 #(.init(16'h%04x)) lut%d_g (.A(c[0]), .B(c[1]), .C(c[2]), .D(c[3]), .Z(lut%d_gold));" % (init, n, n))
    p("LUT4_gate #(.INIT(16'h%04x)) lut%d_t (.A(c[0]), .B(c[1]), .C(c[2]), .D(c[3]), .Z(lut%d_gate));" % (init, n, n))
    comb("LUT4 %04x" % init, "lut%d_gold" % n, "lut%d_gate" % n)

for cell, ports in (("PFUMX", (".ALUT(c[0])", ".BLUT(c[1])", ".C0(c[2])")),
                    ("L6MUX21", (".D0(c[0])", ".D1(c[1])", ".SD(c[2])")),
                    ("INV", (".A(c[0])",))):
    p("wire %s_gold, %s_gate;" % (cell, cell))
    p("%s %s_g (%s, .Z(%s_gold));" % (cell, cell, ", ".join(ports), cell))
    p("%s_gate %s_t (%s, .Z(%s_gate));" % (cell, cell, ", ".join(ports), cell))
    comb(cell, cell + "_gold", cell + "_gate")

# CCU2C: random INITs plus the one arith_map_ecp3.v uses, every INJECT1
# combination, and both ways of writing the INIT on our side.
inits = [(0x96AA, 0x96AA)] + [(random.getrandbits(16), random.getrandbits(16)) for _ in range(40)]
n = 0
for i0, i1 in inits:
    for inj0 in ("NO", "YES"):
        for inj1 in ("NO", "YES"):
            for as_string in (False, True):
                if as_string and n % 3:
                    n += 1
                    continue
                ports = ".CIN(c[8]), .A0(c[0]), .B0(c[1]), .C0(c[2]), .D0(c[3]), .A1(c[4]), .B1(c[5]), .C1(c[6]), .D1(c[7])"
                p("wire [2:0] ccu%d_gold, ccu%d_gate;" % (n, n))
                p("CCU2C #(.INIT0(16'h%04x), .INIT1(16'h%04x), .INJECT1_0(\"%s\"), .INJECT1_1(\"%s\")) ccu%d_g (%s, .S0(ccu%d_gold[0]), .S1(ccu%d_gold[1]), .COUT(ccu%d_gold[2]));"
                  % (i0, i1, inj0, inj1, n, ports, n, n, n))
                if as_string:
                    params = ".INIT0(\"0x%04X\"), .INIT1(\"0x%04x\")" % (i0, i1)
                else:
                    params = ".INIT0(16'h%04x), .INIT1(16'h%04x)" % (i0, i1)
                p("CCU2C_gate #(%s, .INJECT1_0(\"%s\"), .INJECT1_1(\"%s\")) ccu%d_t (%s, .S0(ccu%d_gate[0]), .S1(ccu%d_gate[1]), .COUT(ccu%d_gate[2]));"
                  % (params, inj0, inj1, n, ports, n, n, n))
                comb("CCU2C %04x %04x %s %s %s" % (i0, i1, inj0, inj1, "str" if as_string else "num"),
                     "ccu%d_gold" % n, "ccu%d_gate" % n)
                n += 1

# Registers
ffs = [
    ("FD1S3AX", ".D(d), .CK(clk)"),
    ("FD1S3AY", ".D(d), .CK(clk)"),
    ("FD1S3BX", ".D(d), .CK(clk), .PD(rst)"),
    ("FD1S3DX", ".D(d), .CK(clk), .CD(rst)"),
    ("FD1S3IX", ".D(d), .CK(clk), .CD(rst)"),
    ("FD1S3JX", ".D(d), .CK(clk), .PD(rst)"),
    ("FD1P3AX", ".D(d), .SP(cen), .CK(clk)"),
    ("FD1P3AY", ".D(d), .SP(cen), .CK(clk)"),
    ("FD1P3BX", ".D(d), .SP(cen), .CK(clk), .PD(rst)"),
    ("FD1P3DX", ".D(d), .SP(cen), .CK(clk), .CD(rst)"),
    ("FD1P3IX", ".D(d), .SP(cen), .CK(clk), .CD(rst)"),
    ("FD1P3JX", ".D(d), .SP(cen), .CK(clk), .PD(rst)"),
]
for cell, ports in ffs:
    p("wire %s_gold, %s_gate;" % (cell, cell))
    p("%s #(.GSR(\"DISABLED\")) %s_g (%s, .Q(%s_gold));" % (cell, cell, ports, cell))
    p("%s_gate #(.GSR(\"DISABLED\")) %s_t (%s, .Q(%s_gate));" % (cell, cell, ports, cell))
    seq(cell, cell + "_gold", cell + "_gate")

# Distributed RAM, with a non-trivial initial content
for n, iv in enumerate(("0x0123456789abcdef", "0xFEDCBA9876543210", "0x%016x" % random.getrandbits(64))):
    ports = (".DI3(di[3]), .DI2(di[2]), .DI1(di[1]), .DI0(di[0]), .WAD3(wad[3]), .WAD2(wad[2]), .WAD1(wad[1]), .WAD0(wad[0]), "
             ".WRE(wre), .WCK(clk), .RAD3(rad[3]), .RAD2(rad[2]), .RAD1(rad[1]), .RAD0(rad[0])")
    p("wire [3:0] ram%d_gold, ram%d_gate;" % (n, n))
    p("DPR16X4C #(.initval(\"%s\")) ram%d_g (%s, .DO3(ram%d_gold[3]), .DO2(ram%d_gold[2]), .DO1(ram%d_gold[1]), .DO0(ram%d_gold[0]));" % (iv, n, ports, n, n, n, n))
    p("DPR16X4C_gate #(.initval(\"%s\")) ram%d_t (%s, .DO3(ram%d_gate[3]), .DO2(ram%d_gate[2]), .DO1(ram%d_gate[1]), .DO0(ram%d_gate[0]));" % (iv, n, ports, n, n, n, n))
    seq("DPR16X4C %s" % iv, "ram%d_gold" % n, "ram%d_gate" % n)

p("task check_comb; begin")
for name, g, t in checks_comb:
    p("  if (%s !== %s) begin errors = errors + 1; if (errors < 20) $display(\"MISMATCH %s: c=%%b gold=%%b gate=%%b\", c, %s, %s); end" % (g, t, name, g, t))
p("end endtask")
p("task check_seq; begin")
for name, g, t in checks_seq:
    p("  if (%s !== %s) begin errors = errors + 1; if (errors < 20) $display(\"MISMATCH %s: t=%%0t gold=%%b gate=%%b\", $time, %s, %s); end" % (g, t, name, g, t))
p("end endtask")

p("""
initial begin
	#5;
	pur = 1;
	#5;
	// combinational cells: every input combination
	for (i = 0; i < 512; i = i + 1) begin
		c = i;
		#1;
		check_comb;
	end
	// RAM initial contents, before any write
	for (i = 0; i < 16; i = i + 1) begin
		rad = i;
		#1;
		check_seq;
	end
	// registers and RAM: inputs move while the clock is stable, then the
	// clock moves on its own
	repeat (20000) begin
		{rst, cen, d, wre} = $random;
		{wad, rad, di} = $random;
		#2;
		check_seq;
		#3;
		clk = $random;
		#4;
		check_seq;
		#1;
	end
	if (errors == 0)
		$display("PASS: %0d combinational and %0d sequential comparisons agree", %d, %d);
	else
		$display("FAIL: %0d mismatches", errors);
	$finish;
end
endmodule
""".replace("%0d combinational and %0d sequential comparisons agree\", %d, %d",
            "%d combinational and %d sequential cells agree\"" % (len(checks_comb), len(checks_seq))))

with open(os.path.join(work, "testbench.v"), "w") as f:
    f.write("\n".join(tb))

subprocess.check_call(["iverilog", "-g2005", "-o", os.path.join(work, "tb.vvp"), "-s", "testbench",
                       "-y", gold_dir,
                       os.path.join(work, "testbench.v"), os.path.join(work, "cells_gate.v")])
out = subprocess.check_output(["vvp", "-n", os.path.join(work, "tb.vvp")]).decode()
print(out, end="")
sys.exit(0 if "PASS" in out else 1)
