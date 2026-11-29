# RUN-0030 — ALU adder: candidate investigation and Kogge-Stone implementation

Date: 2026-11-27/29 (UTC). Baseline: published `9ca9694` (RUN-0029 attribution).
Flow: Yosys 0.69+154, OpenSTA 3.1.0, `sky130_fd_sc_hd` tt/25 °C/1.80 V, same
`has_soc.sdc` (sha256 `6abd7b41…`), same ABC constraints.

**Result: 50 MHz setup timing now PASSES on the mapped netlist.** WNS setup
**−1.2141 → +1.8265 ns**, TNS **−107.66 → 0.00 ns**, no violating endpoint
remains, and the `sys_clk` group that carries the core has **+2.8241 ns** of
slack. One RTL change: the ALU's two adders became instances of a 32-bit
Kogge-Stone parallel-prefix adder in `riscv_core.sv`.

| Metric | Before `9ca9694` | After | Δ |
|---|---:|---:|---:|
| WNS setup (worst group) | −1.2141 ns | **+1.8265 ns** | +3.0406 ns |
| TNS setup | −107.66 ns | **0.00 ns** | cleared |
| Violating endpoints | 574 | **0** | −574 |
| Worst `sys_clk` path arrival | 21.0033 ns | **16.9652 ns** | −4.0381 ns |
| Worst `sys_clk` slack | −1.2141 ns | **+2.8241 ns** | +4.0382 ns |
| WNS hold | +0.2544 ns | +0.2544 ns | unchanged |
| Registers | 3,594 | 3,594 | unchanged |
| Mapped cells (Yosys `N cells`) | 44,601 (ripple-module variant) | 44,766 (Kogge-Stone) | +0.4 % |

*Area note:* the published RUN-0028 count of 44,252 is a different tally (STA-side
leaf instances) from the Yosys `N cells` line used here for the three
candidates, so no area delta is claimed against it. On one and the same metric
Kogge-Stone is 165 cells above the ripple-module variant and 84 below the CLA
variant.

No constraint, library, ABC option or SDC line was changed. The divider
(RUN-0027) and SRAM bank-select (RUN-0028) fixes are untouched: this is the
only RTL delta since `9ca9694`.

## 1. Why the adder

RUN-0029 resolved the 21.0033 ns path end to end: `core.pc[2]` →
`alu_a` operand mux → 23-cell `maj3` carry chain (`alu_add`) → `core.alu_out[0]`
→ `mem_misaligned`/exception → `pc_next` select → `core.pc[31]`. The carry
chain alone was **9.10 ns** of it, and the multiplier was proven innocent.

## 2. Candidate investigation (three architectures, one flow)

Three adders with identical behaviour (`s = a + b + cin`) were written and
checked before any was allowed near the core:

| Candidate | Structure |
|---|---|
| ripple | the `+` operator the core had |
| ks | 32-bit Kogge-Stone, 5 prefix stages, `cin` folded into bit 0's generate |
| cla | hybrid: eight 4-bit groups + two-level block carry lookahead |

`probe/tb_adder_probe.v` runs 12,017 checks per candidate — directed carry
propagation/generation/kill patterns, sign edges, block boundaries, both
carry-ins, operand order swapped, and 4,000 random pairs — **0 errors**. The
bench caught two real bugs in the first drafts (a sum-index off-by-one and a
carry-in outside the prefix range), which is why it exists.

Because a standalone probe measured port paths rather than flop-to-flop ones,
the decision was made on the **real core**: each candidate was installed in a
throwaway `riscv_core` variant and taken through the project's own synthesis
template and STA.

| Candidate in the SoC | WNS setup | TNS setup | Cells |
|---|---:|---:|---:|
| ripple (explicit module) | −1.0178 ns | −979.28 ns | 44,601 |
| cla (block lookahead) | +1.3574 ns | 0.00 ns | 44,850 |
| **ks (Kogge-Stone)** | **+1.8265 ns** | **0.00 ns** | **44,766** |

Kogge-Stone wins on both slack and area, so it is the one implemented.

Note the ripple row: merely expressing the same `+` as a module moves TNS from
−107.66 to −979.28 ns. That is a property of ABC's global re-partitioning, not
of the arithmetic — it is why the decision used WNS *and* TNS together and why
every number here is measured, never estimated.

## 3. The change

`rtl/rtl_top/riscv_core.sv`, one hunk plus an appended module:

```systemverilog
-  wire [XLEN-1:0] alu_add = alu_a + alu_b;
-  wire [XLEN-1:0] alu_sub = alu_a - alu_b;
+  wire [XLEN-1:0] alu_add, alu_sub;
+  add32 u_alu_add (.a(alu_a), .b(alu_b),  .cin(1'b0), .s(alu_add), .cout());
+  add32 u_alu_sub (.a(alu_a), .b(~alu_b), .cin(1'b1), .s(alu_sub), .cout());
```

`alu_sub` becomes `a + ~b + 1`, which is the same function as `a - b`; ADD, SUB,
comparisons (`slt`/`sltu` use their own comparators and are untouched), branch
conditions and PC-relative paths keep their existing expressions, so only the
adder's structure changed. The `add32` module is defined in the same file
because `scripts/eda/run_regression.js` compiles `riscv_core.sv` on its own for
the ISA test; a second file would not elaborate there.

## 4. Functional evidence

| Check | Before | After |
|---|---|---|
| `tb_isa` (directed RV32IM + traps) | 47/47 PASS | **47/47 PASS** |
| `tb_alu_arith` (new, directed carries) | 52/52 PASS | **52/52 PASS** |
| `tb_alu_arith` vs carry-in-dropped mutant | — | **8 failures** (discriminates) |
| Adder probe, all three candidates | 12,017 checks | 0 errors |
| Full regression | 30/30 PASS | **31/31 PASS, exit 0** |

`tb_alu_arith` covers 12 operand pairs chosen for carry behaviour (all-zero,
all-propagate, all-generate, signed overflow, byte/nibble boundaries,
alternating patterns, `DEADBEEF+12345678`), checking ADD/SUB/SLT/SLTU against
values computed in the bench itself, plus `blt`/`bgeu` taken-ness and
`auipc`/`jal` PC-relative results. It is now a permanent regression test
(`sim/sim_top/tb_alu_arith.v`, `scripts/eda/run_regression.js`).

## 5. What the critical path is now

The worst `sys_clk` path is still the same loop, 55 cells instead of 57:
`core.pc[2]` → `alu_a` mux → `alu_out[0]` → `mem_misaligned` → `core.pc[31]`,
now 16.9652 ns with +2.8241 ns of slack. The overall WNS (+1.8265 ns) is a
`max_delay` path in the JTAG/CDC group (required 1.8893 ns, actual 0.0628 ns),
not a clocked datapath.

## 6. Caveats (not fixed by this run)

* **Design-rule violations remain**: 3,083 max-slew/max-capacitance violations
  in `design_rules.rpt`, essentially the pre-change 3,071, dominated by
  `sram_inst.g_bank[*].u_macro/addr*` pins. They are pre-existing, are not setup
  violations and are not caused by this change, but a real flow must still
  buffer those nets.
* No clock tree, no parasitics: this is the same ideal-clock, no-SPEF model as
  every earlier number in this series, so it is a synthesis-level result.
* 20 ns is the constrained period; the margin is +2.82 ns on the core group and
  +1.83 ns at the worst (JTAG max_delay) path.

## 7. Reproduction

```bash
# candidate comparison (tag = ripple | ks | cla)
python research/runs/RUN-0030-alu-adder-2026-11-27/make_variants.py
bash  research/runs/RUN-0030-alu-adder-2026-11-27/run_synth_sta.sh \
      research/runs/RUN-0030-alu-adder-2026-11-27/variant/riscv_core_ks.sv ks

# adder correctness
iverilog -g2012 -o build/sim/tb_adder_probe.vvp -s tb_adder_probe \
  research/runs/RUN-0030-alu-adder-2026-11-27/probe/tb_adder_probe.v \
  research/runs/RUN-0030-alu-adder-2026-11-27/probe/adder_{ripple,ks,cla}.sv

# authoritative gate on the installed core
node scripts/eda/run_regression.js
node scripts/eda/run_sta.js
```

## 8. Artifacts

| File | What it is |
|---|---|
| `probe/adder_{ripple,ks,cla}.sv`, `probe/tb_adder_probe.v` | candidates and their 12k-check bench |
| `rtl/add32_{ripple,ks,cla}.sv` | combinational versions used in the SoC variants |
| `variant/riscv_core_{ripple,ks,cla}.sv` | generated core variants (adder swapped only) |
| `artifacts/riscv_core_ks_mutant.sv` | carry-in-dropped negative control |
| `tb_alu_arith.v` | directed ALU bench (installed as `sim/sim_top/tb_alu_arith.v`) |
| `apply_to_core.py`, `make_variants.py`, `fix_probe_ports.py` | the exact transformations |
| `run_synth_sta.sh`, `sta_only.sh`, `run_adder_probe.sh`, `sta_adder.sh`, `sysclk_path.sh` | runners |
| `logs/synth_*.log.gz`, `logs/sta_*.log` | synthesis (gzipped, ~150 KB each) and STA logs |
| `logs/sysclk_path.log`, `logs/path_after.txt` | the post-change `sys_clk` path, named |
| `logs/postfix/` | endpoint enumeration, design rules and top-50 paths (gzipped); `analysis.log` |
| `logs/isa_*.txt`, `logs/alu_*.txt`, `logs/regression_postfix.log` | functional evidence |
| `manifest.json`, `commands.jsonl` | hashes and command log |
