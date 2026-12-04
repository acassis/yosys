#!/usr/bin/env python3
"""Post-synthesis simulation of "synth_lattice -family ecp3" output against
the RTL, using Lattice Diamond's own ECP3 simulation models for every cell.

    python3 test_diamond_ecp3_postsynth.py [--yosys path/to/yosys]
            [--flow map|par|bitgen] [--device LFE3-70EA] [--package FPBGA672]
            [diamond_dir]

The netlist is simulated with Icarus Verilog and Diamond's
cae_library/simulation/verilog/ecp3 (read with -y, nothing is copied), so a
pass means the netlist is functionally right according to Lattice's models,
independently of cells_sim_ecp3.v.

Two properties are given to Diamond as EDIF strings and have no counterpart
in Diamond's Verilog models, so the script rewrites them for simulation only:
  LUT4   .INIT(n), .lut_function("...")  ->  .init(n)
  CCU2C  .INIT0("0xhhhh")                ->  .INIT0(16'hhhhh)
(test_diamond_ecp3_edif.py checks the lut_function strings themselves.)

With --flow the EDIF of the same design is also taken through Diamond itself
(this needs a Diamond licence for the device):
  map     edif2ngd, ngdbuild, map; the mapped design is written back to
          Verilog with ldbanno and simulated against the RTL in the same
          testbench (functional, no SDF)
  par     also par, and the same simulation of the placed and routed design
  bitgen  also bitgen
No pins are constrained, so Diamond picks them itself: the bitstream only
shows that the flow completes and must not be loaded into a board.
"""

import argparse
import os
import re
import subprocess
import sys

ap = argparse.ArgumentParser()
ap.add_argument("--yosys", default="yosys")
ap.add_argument("--flow", choices=("map", "par", "bitgen"))
ap.add_argument("--device", default="LFE3-70EA")
ap.add_argument("--package", default="FPBGA672")
ap.add_argument("--speed", default="8")
ap.add_argument("diamond_dir", nargs="?", default="/usr/local/diamond/3.12/")
args = ap.parse_args()
if os.sep in args.yosys:
    args.yosys = os.path.abspath(args.yosys)
gold_dir = os.path.join(args.diamond_dir, "cae_library/simulation/verilog/ecp3")
if not os.path.isdir(gold_dir):
    sys.exit("%s is not a directory" % gold_dir)

here = os.path.dirname(os.path.abspath(__file__))
work = os.path.join(here, "work_ecp3_postsynth")
os.makedirs(work, exist_ok=True)

DUT = r"""
module dut(input clk, input rst, input en, input oe,
           input [7:0] a, input [7:0] b, input [2:0] sel,
           input [3:0] wa, input [3:0] ra, input [3:0] wd, input we,
           inout io,
           output reg [8:0] sum, output reg [7:0] diff, output reg [7:0] cnt,
           output lt, output reg [7:0] sh, output y, output reg nq,
           output reg [7:0] r, output [3:0] rd, output [2:0] st, output io_in,
           output tz, output slt, output reg [8:0] sumc, output reg [3:0] q);
	// arithmetic on the carry chain
	always @(posedge clk) if (en) sum <= a + b;
	always @(posedge clk) diff <= a - b;
	always @(posedge clk or posedge rst) if (rst) cnt <= 8'hff; else if (en) cnt <= cnt + 8'd3;
	assign lt = a < b;
	// carry into the last stage (signed compare), carry-in that is a signal
	assign slt = $signed(a) < $signed(b);
	always @(posedge clk) sumc <= a + b + oe;
	// wide muxes and plain logic
	always @(posedge clk) if (rst) sh <= 8'h01; else if (en) sh <= {sh[6:0], sh[7] ^ a[sel]};
	assign y = (a[sel] & b[sel ^ 3'd5]) | (cnt[3] ^ sum[2]) | (&a[6:1] ^ |b[7:2]);
	// falling-edge register
	always @(negedge clk) nq <= a[0] ^ b[0];
	// every reset flavour
	always @(posedge clk or posedge rst) if (rst) r[0] <= 1'b0; else r[0] <= a[1];
	always @(posedge clk or posedge rst) if (rst) r[1] <= 1'b1; else if (en) r[1] <= a[2];
	always @(posedge clk) if (rst) r[2] <= 1'b0; else r[2] <= a[3];
	always @(posedge clk) if (rst) r[3] <= 1'b1; else if (en) r[3] <= a[4];
	always @(negedge clk) if (rst) r[4] <= 1'b0; else if (en) r[4] <= a[5];
	always @(posedge clk) if (en) r[5] <= a[6] ^ r[4];
	always @(posedge clk or posedge rst) if (rst) r[6] <= 1'b0; else if (en) r[6] <= a[7];
	always @(negedge clk or posedge rst) if (rst) r[7] <= 1'b1; else if (en) r[7] <= b[1];
	// registers without clock enable: preset, synchronous set, power-up 1
	always @(posedge clk or posedge rst) if (rst) q[0] <= 1'b1; else q[0] <= a[2];
	always @(posedge clk) if (rst) q[1] <= 1'b1; else q[1] <= b[2];
	initial q[2] = 1'b1;
	always @(posedge clk) q[2] <= a[3] ^ b[4];
	initial q[3] = 1'b1;
	always @(posedge clk) if (en) q[3] <= b[5];
	// distributed RAM
	reg [3:0] mem [0:15];
	always @(posedge clk) if (we) mem[wa] <= wd;
	assign rd = mem[ra];
	// small state machine
	reg [2:0] state;
	always @(posedge clk)
		if (rst) state <= 3'd0;
		else case (state)
			3'd0: if (a[0]) state <= 3'd1;
			3'd1: state <= b[0] ? 3'd2 : 3'd4;
			3'd2: if (en) state <= 3'd3;
			3'd3: state <= 3'd0;
			3'd4: if (a[7] & b[7]) state <= 3'd0; else state <= 3'd2;
			default: state <= 3'd0;
		endcase
	assign st = state;
	// bidirectional pad
	assign io = oe ? cnt[0] : 1'bz;
	assign io_in = io;
	// tristate output
	assign tz = oe ? sum[0] ^ b[3] : 1'bz;
endmodule
"""
with open(os.path.join(work, "dut.v"), "w") as f:
    f.write(DUT)

subprocess.check_call([args.yosys, "-q", "-l", "yosys.log", "-p",
                       "read_verilog dut.v; synth_lattice -family ecp3 -top dut -edif dut.edif; "
                       "rename dut dut_gate; write_verilog -noattr gate.v; tee -o stat.txt stat"], cwd=work)

net = open(os.path.join(work, "gate.v")).read()
net, n_lut = re.subn(r"\.INIT\(([^)]*)\),\s*\.lut_function\(\"[^\"]*\"\)", r".init(\1)", net)
net, n_ccu = re.subn(r"\.(INIT[01])\(\"0x([0-9A-Fa-f]{4})\"\)", r".\1(16'h\2)", net)
if "lut_function" in net or re.search(r'INIT[01]\("', net):
    sys.exit("FAIL: could not rewrite all LUT4/CCU2C parameters for simulation")
with open(os.path.join(work, "gate_sim.v"), "w") as f:
    f.write(net)
stat = open(os.path.join(work, "stat.txt")).read()
cells = dict((m.group(2), int(m.group(1))) for m in re.finditer(r"^\s+(\d+)\s+([A-Z][A-Za-z0-9_]+)$", stat, re.M))
for c in ("CCU2C", "LUT4", "PFUMX", "L6MUX21", "DPR16X4C", "INV", "BB", "OBZ", "FD1S3AX", "FD1S3DX", "FD1S3IX",
          "FD1S3AY", "FD1S3BX", "FD1S3JX", "FD1P3AX", "FD1P3AY", "FD1P3BX", "FD1P3DX", "FD1P3IX", "FD1P3JX"):
    if not cells.get(c):
        sys.exit("FAIL: test design does not use %s (%s)" % (c, cells))
print("netlist: " + " ".join("%s=%d" % kv for kv in sorted(cells.items())))

outs = [("sum", 9), ("diff", 8), ("cnt", 8), ("lt", 1), ("sh", 8), ("y", 1), ("nq", 1), ("r", 8), ("rd", 4), ("st", 3), ("io_in", 1), ("tz", 1), ("slt", 1), ("sumc", 9), ("q", 4)]
TB_HEAD = r"""
`timescale 1ns/1ps
module testbench;
	reg pur = 0;
	// Needed by Diamond's register models
	GSR GSR_INST (.GSR(1'b1));
	PUR PUR_INST (.PUR(pur));

	reg clk = 0, rst = 0, en = 0, oe = 0, io_drv = 0, we = 0;
	reg [7:0] a = 0, b = 0;
	reg [2:0] sel = 0;
	reg [3:0] wa = 0, ra = 0, wd = 0;
	wire io = oe ? 1'bz : io_drv;
	integer errors = 0, compared = 0, i, k;
"""
tb = ""
for name, w in outs:
    tb += "\twire [%d:0] %s_rtl, %s_gate;\n" % (w - 1, name, name)
# A released pad reads as 1 here: Diamond gives every pad a pull-up unless
# told otherwise, and the RTL has none.
tb += "\tpullup (tz_rtl);\n\tpullup (tz_gate);\n"
ports = ".clk(clk), .rst(rst), .en(en), .oe(oe), .a(a), .b(b), .sel(sel), .wa(wa), .ra(ra), .wd(wd), .we(we), .io(io)"
tb += "\tdut rtl (%s, %s);\n" % (ports, ", ".join(".%s(%s_rtl)" % (n, n) for n, _ in outs))
tb += "\t@GATE@ gate (%s, %s);\n" % (ports, ", ".join(".%s(%s_gate)" % (n, n) for n, _ in outs))
tb += "\ttask check; begin\n"
for name, w in outs:
    # bits that are X in the RTL (registers and RAM words never written) are
    # don't-care; everything else must match exactly
    tb += ("\t\tfor (k = 0; k < %d; k = k + 1) if (%s_rtl[k] !== 1'bx) begin compared = compared + 1;"
           " if (%s_rtl[k] !== %s_gate[k]) begin errors = errors + 1;"
           " if (errors < 20) $display(\"MISMATCH %s[%%0d] t=%%0t rtl=%%b gate=%%b\", k, $time, %s_rtl[k], %s_gate[k]); end end\n"
           % (w, name, name, name, name, name, name))
tb += "\tend endtask\n"
tb += r"""
	task step; begin
		// inputs move while the clock is stable, then each clock edge alone
		{en, oe, io_drv, we} = $random;
		a = $random; b = $random; sel = $random;
		{wa, ra, wd} = $random;
		#20 clk = 1;
		#20 check;
		#20 clk = 0;
		#20 check;
	end endtask

	initial begin
		#5 pur = 1;
		#15;
		// power-up values, before any clock edge or reset
		check;
		if (q_rtl[3:2] !== 2'b11 || compared < 2) begin
			$display("FAIL: testbench does not see the power-up values");
			$finish;
		end
		// synchronous and asynchronous reset
		rst = 1;
		repeat (3) step;
		rst = 0;
		// fill the RAM so that it is defined in the RTL too
		for (i = 0; i < 16; i = i + 1) begin
			step;
		end
		repeat (20000) begin
			step;
			if (($random & 255) == 0) begin
				// reset now and then, also between clock edges
				#3 rst = 1;
				#3 check;
				step;
				rst = 0;
			end
		end
		if (errors == 0 && compared > 1000000)
			$display("PASS: %0d output bits compared, RTL and @WHAT@ agree", compared);
		else
			$display("FAIL: %0d mismatches in %0d compared bits", errors, compared);
		$finish;
	end
endmodule
"""
TB = TB_HEAD + tb


def simulate(tag, what, gate_module, netlist, libs=()):
    """Simulate one netlist against the RTL; returns True on PASS."""
    with open(os.path.join(work, "testbench_%s.v" % tag), "w") as f:
        f.write(TB.replace("@GATE@", gate_module).replace("@WHAT@", what))
    cmd = ["iverilog", "-g2005", "-o", "tb_%s.vvp" % tag, "-s", "testbench"]
    for lib in tuple(libs) + (gold_dir,):
        cmd += ["-y", lib]
    r = subprocess.run(cmd + ["testbench_%s.v" % tag, "dut.v", netlist], cwd=work,
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    # Icarus notes every min:typ:max delay ldbanno wrote, every pad of
    # Diamond's pulled-up input buffer, and every timing check it skips
    noise = ("Choosing typ expression", "is coerced to inout", "Timing checks are not supported")
    msgs = [l for l in r.stdout.decode().splitlines() if not any(n in l for n in noise)]
    if msgs:
        print("\n".join(msgs))
    if r.returncode:
        sys.exit("FAIL: iverilog (%s)" % tag)
    out = subprocess.check_output(["vvp", "-n", "tb_%s.vvp" % tag], cwd=work).decode()
    print(out, end="")
    return "PASS" in out



ok = simulate("synth", "netlist", "dut_gate", "gate_sim.v")
print("(%d LUT4 and %d CCU2C parameter sets rewritten for Diamond's Verilog models)" % (n_lut, n_ccu))
if not ok:
    sys.exit(1)
if not args.flow:
    sys.exit(0)

# --- the same design through Diamond ----------------------------------------
d = args.diamond_dir.rstrip("/")
env = dict(os.environ)
env["FOUNDRY"] = d + "/ispfpga"
env["PATH"] = d + "/bin/lin64:" + d + "/ispfpga/bin/lin64:" + env["PATH"]
env["LD_LIBRARY_PATH"] = d + "/bin/lin64:" + d + "/ispfpga/bin/lin64"


def diamond(cmd, must_have=None):
    r = subprocess.run(cmd, cwd=work, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    out = r.stdout.decode(errors="replace")
    with open(os.path.join(work, cmd[0] + ".log"), "w") as f:
        f.write(out)
    if "License checkout failed" in out:
        print(out[-600:])
        sys.exit("FAIL: %s: no Diamond licence for %s" % (cmd[0], args.device))
    if r.returncode or re.search(r"^ERROR", out, re.M) or (must_have and must_have not in out):
        print(out[-3000:])
        sys.exit("FAIL: %s" % cmd[0])
    return out


def slice_models():
    """Diamond's models of the mapped slices (SLOGICB, SCCU2C, ...) take their
    clock and data from the "delayed" nets of $setuphold, which Icarus Verilog
    does not drive.  Write copies with those nets tied to their sources into
    the work directory (zero delay, which is what a functional simulation
    wants); they are found before the originals."""
    fixed = os.path.join(work, "slice_models")
    os.makedirs(fixed, exist_ok=True)
    for fn in sorted(os.listdir(gold_dir)):
        if not fn.endswith(".v"):
            continue
        src = open(os.path.join(gold_dir, fn), errors="replace").read()
        ties = []
        for m in re.finditer(r"\$(?:setuphold|recrem)\s*\(([^;]*)\)\s*;", src):
            a = [x.strip() for x in m.group(1).split(",")]
            if len(a) != 9 or not a[7] or not a[8]:
                continue
            for event, delayed in ((a[0], a[7]), (a[1], a[8])):
                sig = re.sub(r"^(posedge|negedge)\s+", "", event.split("&&&")[0].strip())
                tie = "assign %s = %s;" % (delayed, sig)
                if tie not in ties:
                    ties.append(tie)
        if not ties:
            continue
        k = src.rindex("endmodule")
        with open(os.path.join(fixed, fn), "w") as f:
            f.write(src[:k] + "\n// added by test_diamond_ecp3_postsynth.py for Icarus Verilog\n"
                    + "\n".join(ties) + "\n" + src[k:])
    return fixed


def backannotate(ncd, tag, what):
    # -pre keeps the names of Diamond's sub-modules apart between netlists;
    # the top module keeps the name "dut" and is renamed here.  -nopur leaves
    # the power-up reset to the testbench, as for the other netlists.
    diamond(["ldbanno", "-w", "-nopur", "-pre", tag + "_", "-n", "Verilog", "-o", tag + ".vo", ncd, "dut.prf"])
    vo = open(os.path.join(work, tag + ".vo")).read()
    vo, n = re.subn(r"^module\s+dut\s*\(", "module %s_dut (" % tag, vo, flags=re.M)
    if n != 1:
        sys.exit("FAIL: no top module in %s.vo" % tag)
    with open(os.path.join(work, tag + "_sim.vo"), "w") as f:
        f.write(vo)
    if not simulate(tag, what, tag + "_dut", tag + "_sim.vo", (slice_models(),)):
        sys.exit(1)


diamond(["edif2ngd", "-l", "LatticeECP3", "-d", args.device, "dut.edif", "dut.ngo"])
diamond(["ngdbuild", "-a", "LatticeECP3", "-d", args.device, "-p", d + "/ispfpga/ep5c00a/data", "dut.ngo", "dut.ngd"],
        "DRC complete with no errors or warnings")
diamond(["map", "-a", "LatticeECP3", "-p", args.device, "-t", args.package, "-s", args.speed,
         "dut.ngd", "-o", "dut_map.ncd", "-pr", "dut.prf", "-mp", "dut.mrp"])
mrp = open(os.path.join(work, "dut.mrp")).read()
m_w = re.search(r"Number of warnings:\s+(\d+)", mrp)
m_e = re.search(r"Number of errors:\s+(\d+)", mrp)
if not m_w or not m_e or int(m_e.group(1)):
    sys.exit("FAIL: map reported errors, see dut.mrp")
summary = " ".join(re.sub(r"\s+", " ", l.strip()) for l in mrp.splitlines()
                   if re.match(r"\s+Number of (registers|LUT4s|PIO sites used):", l))
print("map: %s warnings, 0 errors; %s" % (m_w.group(1), summary))
backannotate("dut_map.ncd", "map", "mapped design")
if args.flow == "map":
    sys.exit(0)

diamond(["par", "-w", "dut_map.ncd", "dut.ncd", "dut.prf"])
parlog = open(os.path.join(work, "dut.par")).read()
if "All signals are completely routed" not in parlog:
    sys.exit("FAIL: par did not route every signal, see dut.par")
print("par: all signals completely routed")
backannotate("dut.ncd", "par", "placed and routed design")
if args.flow == "par":
    sys.exit(0)

diamond(["bitgen", "-w", "dut.ncd", "dut.bit", "dut.prf"])
print("bitgen: dut.bit, %d bytes (pins not constrained: do not load it into a board)"
      % os.path.getsize(os.path.join(work, "dut.bit")))
