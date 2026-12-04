#!/usr/bin/env python3
"""Check the EDIF that "synth_lattice -family ecp3" writes.

    python3 test_diamond_ecp3_edif.py [--yosys path/to/yosys] [diamond_dir]

Diamond's EDIF reader takes the function of a LUT4 from the "lut_function"
string and ignores INIT, while every Yosys-side check (equiv_opt, simulation)
uses INIT.  A wrong string would therefore go unnoticed by the tests in
tests/arch/ecp3.  This script closes that gap:

 1. Synthesises a design with several hundred LUT functions of 1 to 4 inputs,
    a carry chain, a distributed RAM and all register types, and checks for
    every LUT4 in the EDIF that lut_function and INIT describe the same truth
    table.
 2. If a Diamond installation is given, runs edif2ngd and ngdbuild on the
    EDIF (neither needs a licence), requires a clean DRC, and compares the
    equations Diamond stored in the .ngd with the INITs.

Nothing is placed and routed: map/par/bitgen need a Diamond licence.
"""

import argparse
import collections
import os
import random
import re
import subprocess
import sys

ap = argparse.ArgumentParser()
ap.add_argument("--yosys", default="yosys")
ap.add_argument("--device", default="LFE3-70EA")
ap.add_argument("diamond_dir", nargs="?")
args = ap.parse_args()
if os.sep in args.yosys:
    args.yosys = os.path.abspath(args.yosys)

here = os.path.dirname(os.path.abspath(__file__))
work = os.path.join(here, "work_ecp3_edif")
os.makedirs(work, exist_ok=True)

# --- test design -----------------------------------------------------------
random.seed(2)
NL4 = 300
inits = [0x0001, 0x8000, 0x7fff, 0xfffe, 0x6996, 0xaaaa, 0xcccc, 0xf0f0, 0xff00, 0x5555]
inits += [random.getrandbits(16) for _ in range(NL4 - len(inits))]
v = []
v.append("module top(input clk, rst, en, a, b, c, d, input [7:0] p, q, input [3:0] wa, ra, wd, input we,")
v.append("           output [%d:0] y4, output [7:0] y3, output [3:0] y2, output y1," % (NL4 - 1))
v.append("           output reg [8:0] s, output [3:0] rd, output reg [5:0] r);")
for i, init in enumerate(inits):
    v.append("  LUT4 #(.INIT(16'h%04x)) u%d (.A(a), .B(b), .C(c), .D(d), .Z(y4[%d]));" % (init, i, i))
for i in range(8):
    v.append("  assign y3[%d] = 8'h%02x >> {c, b, a};" % (i, random.choice([0x96, 0xe8, 0x17, 0x2b, 0xd4, 0x69, 0x3c ^ i, 0xca])))
for i, tt in enumerate((0x6, 0x8, 0xe, 0x1)):
    v.append("  assign y2[%d] = 4'h%x >> {b, a};" % (i, tt))
v.append("  assign y1 = ~a;")
v.append("  always @(posedge clk) if (en) s <= p + q;")
v.append("  reg [3:0] mem [0:15];")
v.append("  always @(posedge clk) if (we) mem[wa] <= wd;")
v.append("  assign rd = mem[ra];")
v.append("  always @(posedge clk or posedge rst) if (rst) r[0] <= 1'b0; else r[0] <= a;")
v.append("  always @(posedge clk or posedge rst) if (rst) r[1] <= 1'b1; else if (en) r[1] <= b;")
v.append("  always @(posedge clk) if (rst) r[2] <= 1'b0; else r[2] <= c;")
v.append("  always @(posedge clk) if (rst) r[3] <= 1'b1; else if (en) r[3] <= d;")
v.append("  always @(negedge clk) r[4] <= a ^ d;")
v.append("  initial r[5] = 1'b1;")
v.append("  always @(posedge clk) r[5] <= b & c;")
v.append("endmodule")
with open(os.path.join(work, "top.v"), "w") as f:
    f.write("\n".join(v) + "\n")

subprocess.check_call([args.yosys, "-q", "-l", "yosys.log", "-p",
                       "read_verilog top.v; synth_lattice -family ecp3 -top top -edif top.edif"], cwd=work)

# --- 1. lut_function against INIT -------------------------------------------
edif = open(os.path.join(work, "top.edif")).read()


def truth_table(expr, neg):
    """16-bit truth table of a sum-of-products over A, B, C, D.
    neg is the negation prefix ('!' in EDIF, '~' in the .ngd); the product
    operator is a blank in EDIF and '*' in the .ngd."""
    py = expr.replace(neg, " not ").replace("*", " and ").replace("+", " or ")
    # blanks between literals are ANDs in the EDIF form
    py = re.sub(r"([ABCD01])\s+(?=(not\s+)?[ABCD01])", r"\1 and ", py)
    tt = 0
    for i in range(16):
        env = {"A": bool(i & 1), "B": bool(i & 2), "C": bool(i & 4), "D": bool(i & 8)}
        if eval(py, {"__builtins__": {}}, env):
            tt |= 1 << i
    return tt


luts = re.findall(r'\(instance\s+(?:\(rename\s+\S+\s+"[^"]*"\)|\S+)\s+\(viewRef\s+\S+\s+\(cellRef\s+LUT4\s+\(libraryRef\s+\S+\)\)\)'
                  r'\s*((?:\(property\s+\S+\s+\((?:integer\s+\d+|string\s+"[^"]*")\)\)\s*)*)\)', edif)
if len(luts) < NL4:
    sys.exit("FAIL: only %d LUT4 instances found in the EDIF" % len(luts))
edif_tts = collections.Counter()
for props in luts:
    m_init = re.search(r"\(property\s+INIT\s+\(integer\s+(\d+)\)\)", props)
    m_fn = re.search(r'\(property\s+lut_function\s+\(string\s+"([^"]*)"\)\)', props)
    if not m_init or not m_fn:
        sys.exit("FAIL: LUT4 without INIT or lut_function: %s" % props)
    init = int(m_init.group(1))
    tt = truth_table(m_fn.group(1), "!")
    if tt != init:
        sys.exit('FAIL: lut_function "%s" is %04x but INIT is %04x' % (m_fn.group(1), tt, init))
    edif_tts[tt] += 1
missing = [i for i in inits if edif_tts[i] == 0]
if missing:
    sys.exit("FAIL: %d instantiated LUT4 functions are not in the EDIF, e.g. %04x" % (len(missing), missing[0]))
print("EDIF: %d LUT4, %d distinct functions, lut_function == INIT for all" % (len(luts), len(edif_tts)))

for prop, want in (("INIT0", r'string "0x[0-9A-Fa-f]{4}"'), ("INIT1", r'string "0x[0-9A-Fa-f]{4}"'),
                   ("initval", r'string "0x[0-9A-Fa-f]{16}"'), ("GSR", r'string "DISABLED"')):
    vals = re.findall(r"\(property\s+%s\s+\(([^)]*)\)\)" % prop, edif)
    bad = [x for x in vals if not re.fullmatch(want, x)]
    if not vals or bad:
        sys.exit("FAIL: property %s: %d values, unexpected: %s" % (prop, len(vals), bad[:3]))
cells = collections.Counter(re.findall(r"\(cellRef\s+(\w+)", edif))
for c in ("CCU2C", "DPR16X4C", "FD1S3DX", "FD1P3BX", "FD1S3IX", "FD1P3JX", "FD1S3AX", "FD1S3AY", "FD1P3AX", "INV", "IB", "OB", "VHI"):
    if not cells[c]:
        sys.exit("FAIL: no %s in the EDIF" % c)
bad = [c for c in cells if c.startswith(("TRELLIS", "GND", "VCC")) or "$" in c]
if bad:
    sys.exit("FAIL: non-Diamond cells in the EDIF: %s" % bad)
print("EDIF: cell types " + " ".join("%s=%d" % kv for kv in sorted(cells.items()) if kv[0] != "top"))

# --- 2. what Diamond makes of it --------------------------------------------
if not args.diamond_dir:
    print("PASS (Diamond not given, EDIF import not checked)")
    sys.exit(0)

d = args.diamond_dir.rstrip("/")
env = dict(os.environ)
env["FOUNDRY"] = d + "/ispfpga"
env["PATH"] = d + "/bin/lin64:" + d + "/ispfpga/bin/lin64:" + env["PATH"]
env["LD_LIBRARY_PATH"] = d + "/bin/lin64:" + d + "/ispfpga/bin/lin64"
for cmd in (["edif2ngd", "-l", "LatticeECP3", "-d", args.device, "top.edif", "top.ngo"],
            ["ngdbuild", "-a", "LatticeECP3", "-d", args.device, "-p", d + "/ispfpga/ep5c00a/data", "top.ngo", "top.ngd"]):
    r = subprocess.run(cmd, cwd=work, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    out = r.stdout.decode(errors="replace")
    with open(os.path.join(work, cmd[0] + ".log"), "w") as f:
        f.write(out)
    if r.returncode or "ERROR" in out:
        print(out)
        sys.exit("FAIL: %s" % cmd[0])
log = open(os.path.join(work, "ngdbuild.log")).read()
if "DRC complete with no errors or warnings" not in log:
    print(log)
    sys.exit("FAIL: ngdbuild DRC not clean")

# Diamond stores each distinct LUT equation once, as "Z=<sum of products>".
ngd = open(os.path.join(work, "top.ngd"), "rb").read()
eqs = set(m.group(1).decode() for m in re.finditer(rb"Z=([()~*+ABCD01]+)", ngd))
ngd_tts = set(truth_table(e, "~") for e in eqs)
if ngd_tts != set(edif_tts):
    sys.exit("FAIL: functions in the .ngd differ from the EDIF: %d only in EDIF, %d only in .ngd"
             % (len(set(edif_tts) - ngd_tts), len(ngd_tts - set(edif_tts))))
m = re.search(r"(\d+) blocks expanded", log)
print("Diamond: edif2ngd and ngdbuild clean (%s blocks expanded), %d distinct LUT equations match the INITs"
      % (m.group(1) if m else "?", len(eqs)))
print("PASS")
