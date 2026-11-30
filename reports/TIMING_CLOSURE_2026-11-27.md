# Timing closure investigation — 50 MHz setup met

**Run:** `research/runs/RUN-0027-timing-closure-2026-11-27`
**Baseline (unchanged, still published):** `09e2eaa` — WNS setup `−106.4775 ns`
**Engine:** OpenSTA 3.1.0 (WSL2), Yosys 0.69+154, sky130_fd_sc_hd TT 1.8 V / 25 C
**Result:** WNS `−106.4775 ns` → `−8.4509 ns`; TNS `−104736.49 ns` → `−848.81 ns`.
That run still failed at 50 MHz; the three follow-up runs closed it.

| Run | Change | WNS setup | TNS setup |
|---|---|---:|---:|
| RUN-0027 (this report) | divider rebalance | −8.4509 ns | −848.81 ns |
| RUN-0028 (§9) | indexed SRAM bank-read select | −1.2141 ns | −107.66 ns |
| RUN-0029 (§10) | none — attribution only | −1.2141 ns | −107.66 ns |
| **RUN-0030 (§11)** | **Kogge-Stone ALU adder** | **+1.8265 ns** | **0.00 ns** |

50 MHz (20 ns) setup now **PASSES** on the mapped netlist with zero violating
endpoints. The SDC was never relaxed in any of the four runs. What that does and
does not cover is spelled out in §11.3.

This report is the investigation the second external review asked for: extract
the worst paths, cluster the failing endpoints, name the dominant cause, rank
the bottlenecks, make one evidence-supported change, and measure it before and
after. It does not claim signoff, and it does not change the deadline.

---

## 1. Method

The release gate (`scripts/eda/run_sta.js`) reports three paths, which is enough
to pass or fail a build but not enough to rank bottlenecks: WNS is one path,
while TNS is a sum over every failing endpoint. A read-only analysis script
(`scripts/sta/has_soc_path_analysis.tcl`, new) now enumerates up to N paths in
one-line form, emits the top 50 as JSON with both startpoint and endpoint, and
reports design-rule violations. Clustering is read directly from the JSON and
the one-line reports; no second tool was added.

All numbers below are from the same mapped netlist the release gate measured,
with the same unmodified SDC. Nothing in the SDC was relaxed: no new exception,
no clock-group change, no multicycle. The 20 ns clock, 100 ps setup uncertainty,
2 ns JTAG CDC bound and two documented exceptions are exactly as published.

| Artifact | SHA-256 |
|---|---|
| Baseline netlist `has_soc_gate.v` (09e2eaa) | `f9cdd8338c12a22fc35b3433eb68f0c4dfeb589326d4090c8ff67d07eba7252b` |
| Post-fix netlist | `16d833870fb7fefbea6a7f54c7c0b05a6fa622618f2cf8555b54dc1c18fa45af8` |
| SDC (unchanged in both runs) | `6abd7b41c262b9d3cb32e7c6beafdf28bd4cf11bec8961e6027c0fabce21c80c` |

The baseline netlist is archived gzipped at
`research/runs/RUN-0027-timing-closure-2026-11-27/artifacts/has_soc_gate_prefix.v.gz`
so the "before" measurement can be re-analysed without re-synthesising, even
though `build/` is not tracked.

## 2. Baseline characterisation

Every violating endpoint was enumerated (3,000 paths requested; OpenSTA
returned the 1,536 endpoints that exist, of which 1,160 violate, summing to
`−104736.5 ns` — identical to the gate's TNS, so the enumeration is complete
rather than sampled).

| Slack band | Endpoints | Slack contributed |
|---|---|---|
| < −90 ns | **992** | **−103946.3 ns (99.25% of TNS)** |
| −20 … −5 ns | 96 | −753.1 ns |
| −1 … 0 ns | 72 | −37.2 ns |

The worst path was `_074266_` → {`_075354_`, `_075366_`, `_075699_` …}
(3,422 registers, 469 cells between flop pins). Composition of that one path:

* 114 `maj3` majority gates (sky130's full-adder carry cell) in a single serial
  chain, ~0.39 ns each — about 92% of the 126.24 ns arrival time;
* an `87`-fanout `clkbuf_1` at the start contributing 2.49 ns of net delay and
  a 3.13 ns slew;
* 46 `mux2` and ~150 AND-OR-INVERT cells interspersed.

`maj3` chains are carry chains. A 32-bit ripple datapath is ~32 stages; 114
stages means roughly 3–4 dependent 32-bit additions, i.e. a restoring divider's
per-iteration subtract/mux loop, flattened into one combinational cone.

## 3. Root cause

`rtl/rtl_top/riscv_core.sv` computed the whole M extension combinationally:

```systemverilog
3'b100: muldiv_out = $signed(rs1_val) / $signed(rs2_val);
3'b101: muldiv_out = rs1_val / rs2_val;
3'b110: muldiv_out = $signed(rs1_val) % $signed(rs2_val);
3'b111: muldiv_out = rs1_val % rs2_val;
```

Yosys expands `$div`/`$mod` into a 32-step restoring divider: 32 serial
conditional subtracts, each a 32-bit carry chain plus a select. `muldiv_out`
feeds `wb_data`, which is the write-data input of every register-file bit, so a
single divider cone put 1,024 register-file endpoints behind a ~470-level path.
The 992 endpoints at < −90 ns in §2 are those write ports; the whole cluster
moved together, which is why 99% of the energy sat in one place.

The multiplier was not the dominant term, and this is measured rather than
assumed: after the divider was removed the worst path is an SRAM read-data
chain, and no multiplier path appears in the remaining clusters.

Attribution is structural, not inferred from names: the cell mix (114 `maj3`
carry stages), the 469-level depth, the common startpoint shared by the three
worst endpoints, and the disappearance of the entire cluster when the operator
was removed all point at the same construct.

## 4. The change

One optimization, confined to `riscv_core.sv`:

* `S_DIV` is added as a fifth state (`logic [2:0]` state encoding).
  DIV/DIVU/REM/REMU start it from `S_EXEC` and retire from it; MUL remains
  combinational and still retires from `S_EXEC`.
* The divider keeps magnitude registers, a 33-bit partial remainder, a 32-bit
  quotient and a 6-bit counter; one quotient bit is produced per cycle.
* Architecturally defined cases bypass the iteration: divide by zero
  (quotient all-ones, remainder = dividend) and signed overflow
  (`0x80000000 / -1` → quotient `0x80000000`, remainder 0).
* Sign fixup is applied from the latched operand signs at retirement.
* `minstret` and `pc` advance once, at retirement, not at start.
* Both retirement paths drive **one** register-file write port
  (`if (wb_we) rf[rd] <= wb_val`). This matters: the first version used a
  separate `if (div_wb) rf[rd] <= div_result;` statement and synthesis turned it
  into one global enable net with **909 loads**, 3.19 pF, a 36 ns slew and
  25.15 ns of net delay — a new worst path at `−9.37 ns`. Merging both paths
  into one write port restored the per-entry select (`wb_we && rd == i`); the
  worst fanout in the final netlist is 69, against 67 in the baseline.

Cost: 32 iteration cycles plus a fixup/writeback cycle per divide. This core is
multi-cycle and does not overlap instructions, so latency rises and throughput
does not change. Cell count falls from 52,549 to 46,696 (−11.1%); register count
rises from 3,422 to 3,594 (+172) for the divider state.

## 5. Before / after

Same RTL file set, same SDC, same corner, same tool versions.

| Metric | Baseline `09e2eaa` | After | Change |
|---|---|---|---|
| WNS setup | −106.4775 ns | **−8.4509 ns** | +98.03 ns (92.1% recovered) |
| TNS setup | −104736.49 ns | **−848.81 ns** | 123× smaller |
| WNS hold | +0.2544 ns | +0.2544 ns | unchanged |
| Violating endpoints | 1,160 | 632 | −528 |
| Endpoints < −90 ns | 992 | **0** | cluster removed |
| Registers | 3,422 | 3,594 | +172 |
| Sky130 cells | 52,549 | 46,696 | −5,853 |

The worst path after the change is a different failure mode:

```
Startpoint: sram_inst.g_bank[1].u_macro (falling edge, macro clk0 → dout0[19])
Endpoint:   _54409_/D
70 cells, of which 60 are cascaded 2:1 muxes
arrival 28.2349 ns, required 19.7840 ns, slack −8.4509 ns
```

This is not the divider and it was not introduced by this change: it is the
pre-existing −20…−5 ns cluster (96 endpoints, −752 ns) that the 126 ns paths
had been hiding.

## 6. Functional evidence

The rewrite touches ISA semantics, so it was checked before timing:

| Check | Result |
|---|---|
| `tb_isa.v` (directed RV32IM, hand-encoded; includes DIVU/REM by zero, signed overflow) | **47/47 checks pass** |
| `tb_muldiv_sign.v` (new, RUN-0027): ordinary signed division sign fixup, 10 cases | **10/10 pass on both the published core and the new core** |
| Full regression (`node scripts/eda/run_regression.js`) | **30/30 PASS, exit 0** (15 min, log `logs/regression_postfix.txt`) |

`tb_muldiv_sign.v` runs the same program against `git show 09e2eaa:rtl/rtl_top/riscv_core.sv`
and against the new core; identical memory contents is the equivalence evidence
for the cases `tb_isa.v` does not cover (`-7/2`, `7/-2`, `-7/-2`, `-1000/7`,
and their remainders).

## 7. Regression and limitations

The full regression was re-run after the change: **30/30 PASS, exit 0**
(`logs/regression_postfix.txt`, started `16:44:49Z`, finished `16:59:43Z`).
That includes the directed ISA bench, the preload-free production boot bench,
the AXI split-channel bench and the CSR bench.

Limits of this result, stated so they cannot be mistaken for closure:

* **50 MHz still fails.** WNS is `−8.4509 ns`; the design does not meet the
  clock. This is progress, not closure.
* Single TT corner, ideal clocks, no SPEF, no CTS, pre-layout — unchanged from
  the baseline's stated scope.
* The divider is now a 34-cycle multi-cycle unit, but the core still has no
  pipeline: a divide blocks fetch. That is a performance choice, not a timing
  claim.
* No formal equivalence proof between the two cores; the evidence is directed
  simulation plus the recorded pre/post test outputs.
* The multiply path was not independently characterised after the RUN-0027
  change, because it was no longer the worst path. After RUN-0028 it *is* the
  worst path (21.00 ns, 23 `maj3` carry cells, no memory instance), which is the
  structural evidence that it is the next bottleneck (§9.3).

## 8. Ranked remaining bottlenecks

| Rank | Bottleneck | Evidence | Fix (not done here) |
|---|---|---|---|
| 1 | ~~SRAM bank read-data select is a 64-deep priority mux chain (`sram_macro_wrap.sv`: `for (k…) if (rd_bank_q == k) rd_dout = dout0_bank[k];`)~~ **FIXED in RUN-0028** | Worst path before: ~60 cascaded `mux2`, 28.23 ns arrival, 96 endpoints, −752 ns. After: 6 `mux2`, the cluster is empty | Indexed select, §9 |
| 1 (new) | Single-cycle `pc → alu_a mux → ALU adder → mem_misaligned/exception → pc_next` loop, WNS −1.2141 ns. **Not the multiplier** | §10: startpoint `core.pc[2]`, endpoint `core.pc[31]`; 9.10 ns adder, 4.87 ns on the pc net, 4.48 ns alignment/exception, 1.59 ns pc_next select. Zeroing all three multipliers makes WNS worse (§10.2) | An explicit parallel-prefix adder and real buffering of the 86-load pc net, each as its own phase. A multiply change is not justified by this evidence |
| 2 | 574 violating endpoints, 509 of them within 1 ns | §9.2 histogram, §10.2 | Distributed sizing; no single cone carries the deficit |
| 3 | No clock tree (ideal clocks in STA) | SDC scope note | CTS in a real P&R flow |

Rank 1 is a small, well-localised RTL change in a file this investigation did
not otherwise touch, and it is the natural next step. It was deliberately not
bundled here: the review asked for one evidence-supported optimization with a
clean before/after, and mixing two changes would make the attribution weaker.

## 9. RUN-0028 — SRAM bank read-data select (same day)

Run: `research/runs/RUN-0028-sram-bank-select-2026-11-27/`. One hunk in one
file, `rtl/rtl_top/sram_macro_wrap.sv` (9+/4−); `riscv_core.sv` untouched, so
the divider fix is preserved.

```systemverilog
-    for (int k = 0; k < NUM_MACROS; k++) begin
-      if (rd_bank_q == k[BANK_AW-1:0]) rd_dout = dout0_bank[k];
-      if (ir_bank_q == k[BANK_AW-1:0]) ir_dout = dout1_bank[k];
-    end
+    if (rd_bank_q < NUM_MACROS) rd_dout = dout0_bank[rd_bank_q];
+    if (ir_bank_q < NUM_MACROS) ir_dout = dout1_bank[ir_bank_q];
```

The bounds test keeps the chain's old "no match → `'0`" behaviour for an X or
out-of-range captured bank; the one-cycle bank capture and all handshakes are
unchanged.

### 9.1 Discriminating test

`tb_bank_select.v` writes a unique pattern to two words of all 64 banks, then
reads word 0 in bit-reversed bank order, word 7 ascending, instruction-fetches
word 0 in a 37-step permutation, and does back-to-back opposite-bank reads. It
prints a digest of every (address, data) pair.

| Run | checks | errors | digest |
|---|---|---|---|
| prefix (published `8dfb09d`) | 324 | 0 | `0d61aa60` |
| postfix | 324 | 0 | `0d61aa60` |
| mutant (`dout0_bank[k ^ 1]`) | 324 | 196 | `xxxxxxxx` |

The mutant fails exactly the 128 AXI bank reads, 64 i-fetches and 4 b2b reads,
so the bench does discriminate bank identity. Identical digests are the
equivalence evidence. Existing `tb_sram_macro_wrap.v` still passes (82 checks,
`NEG_BANK` and `NEG_STROBE` both rejected), `tb_isa.v` 47/47, regression 30/30.

### 9.2 Measured result (same SDC, corner, libraries, tool)

| Metric | Prefix | Postfix | Change |
|---|---|---|---|
| WNS setup | −8.4509 ns | **−1.2141 ns** | +7.2368 ns |
| TNS setup | −848.81 ns | **−107.66 ns** | 7.9× |
| Violating endpoints | 632 | 574 | −58 |
| Endpoints < −5 ns | 96 (−752.02 ns) | **0** | cluster removed |
| Endpoints −1…0 ns | 536 (−96.79 ns) | 509 (−34.11 ns) | −45 % |
| Worst-path `mux2` | 60 | 6 | −54 |
| Worst-path arrival | 28.2349 ns | 21.0033 ns | −7.23 ns |
| Cells | 46,696 | 44,252 | −5.2 % |
| Registers / hold WNS | 3,594 / +0.2544 ns | 3,594 / +0.2544 ns | unchanged |

### 9.3 What replaced it, and what is *not* claimed

The new worst path (21.0033 ns) is 57 cells of carry logic: 23 `maj3`, 6
`mux2`, no `sram_inst` instance anywhere on it, startpoint flop fanning out to
86 loads. That is an arithmetic adder cone. It is *consistent with* the
combinational multiply being the next bottleneck, but this run did not prove
that by ablation or by a MUL-only characterisation; the attribution is the
first task of the next phase. That attribution is done in §10: the cone is the
ALU adder inside the `pc → pc_next` loop, and the multiplier is exonerated.
**50 MHz still fails at WNS −1.2141 ns.**

## 10. RUN-0029 — MUL attribution: the multiplier is not the next bottleneck

Run: `research/runs/RUN-0029-mul-attribution-2026-11-27/`. **No RTL changed**
(`git diff -- rtl/` is empty); this phase was attribution only.

### 10.1 The path, resolved to RTL

RUN-0028 §9.3 could only say the multiply was *consistent with* the 21.0033 ns
path. Re-mapping the same RTL with `src` attributes kept the escaped bus names
in the netlist, so the path resolves end to end:

| Segment | Arrival (ns) | Cost (ns) | RTL anchor |
|---|---:|---:|---|
| Clock-to-Q, `core.pc[2]` | 0.3109 | 0.31 | `pc` flop `_64744_` |
| Two `clkbuf_1` on the pc net | 5.1793 | 4.87 | 86-pin aggregate net |
| `alu_a` operand mux | 5.8333 | 0.65 | `assign alu_a = … ? pc : rs1_val;` |
| 23-cell `maj3` carry chain | 14.9313 | 9.10 | `assign alu_add = alu_a + alu_b;` |
| Alignment / exception muxing | 19.4129 | 4.48 | `assign mem_misaligned = … alu_out[1:0] …` |
| `pc_next` select to D | 21.0033 | 1.59 | `assign pc_next = (opcode == OP_JAL) ? …` |

The endpoint flop `_66077_` holds `core.pc[31]`. The path is therefore a closed
**pc → pc_next** combinational loop: operand mux, ALU adder, address-alignment
decision, exception selection and the pc mux all inside one clock period. There
is no multiply cell anywhere on it (23 `maj3`, 6 `mux2`, 5 `clkbuf_1`).

### 10.2 Ablations (same template, same SDC, same libraries)

| Variant | WNS | TNS | Cells | Registers |
|---|---:|---:|---:|---:|
| Baseline `83b7e01` | −1.2141 | −107.66 | 44,252 | 3,594 |
| All three `prod_*` zeroed | −1.8206 | −1110.91 | 32,314 | 3,594 |
| Only `prod_uu` kept | −2.2110 | −2289.03 | 37,901 | 3,594 |
| `alu_add` zeroed | −1.2007 | −1051.42 | 44,723 | 3,594 |

Removing all three multipliers deletes 11,938 cells and makes timing **worse**;
keeping one of three buys area and nothing else (the three products are
parallel, so their depth is the depth of one). The `alu_add` ablation leaves
WNS essentially unchanged while TNS degrades tenfold, which shows the residual
deficit is distributed over hundreds of near-critical endpoints, not carried by
any single removable cone — ABC re-partitions and the maximum simply moves.

### 10.3 The four variants, measured standalone

`probe/mul_probe.sv` registers operands and results around each product and is
mapped and timed with the same flow (`probe/probe.sdc`, 20 ns): **PASS**, setup
WNS +7.0887 ns, hold +0.5289 ns. The three worst paths all terminate in
`mulhu_uu` — MULHU is the slowest variant at ≈12.7 ns including clock-to-Q and
setup, i.e. about 7 ns of margin at 50 MHz. MUL, MULH and MULHSU are faster.

So even the worst multiply variant would pass on its own. The core fails
because of the loop in §10.1, not because of arithmetic width.

### 10.4 What this rules out

A serialised or pipelined MUL — the obvious next step had the hypothesis held —
would have cost ISA-retirement risk and changed the core's latency for **zero**
timing gain. That work is not started, and should not be, on this evidence.
Two flow checks were also run and rejected: a name-sanitised netlist and a
correctly bit-blasted `core.pc` both reproduce −1.2141488158527418 /
−107.65510743128912 exactly, so the flow and the 4.87 ns pc-net cost are real.
An earlier bit-blast that left part-selects dangling reported +0.7128 ns; it is
recorded in the run README (§7) as a rejected experiment, not a result.

## 11. RUN-0030 — the ALU adder: three candidates measured, Kogge-Stone implemented

Run: `research/runs/RUN-0030-alu-adder-2026-11-27/`. Baseline is the published
`9ca9694`, whose RTL is identical to `83b7e01` (RUN-0029 changed documents only),
so the −1.2141 ns starting point is the same netlist.
**This is a real RTL change**, unlike §10: the two adder expressions in
`riscv_core.sv` became Kogge-Stone prefix adders, and nothing else moved.

### 11.1 Candidates, measured in the real core (not in a probe)

Three adders with identical behaviour (`s = a + b + cin`) were first checked by
simulation — 12,017 directed and random checks each, 0 errors — and then each
was installed in a throwaway core variant and run through the project's own
synthesis template and STA, same SDC, same libraries, same ABC options:

| Candidate | WNS setup | TNS setup | Cells (Yosys) |
|---|---:|---:|---:|
| ripple (the `+` as a module) | −1.0178 ns | −979.28 ns | 44,601 |
| hybrid CLA (8 × 4-bit + block carry) | +1.3574 ns | 0.00 ns | 44,850 |
| **Kogge-Stone (5 prefix stages)** | **+1.8265 ns** | **0.00 ns** | **44,766** |

The hybrid the brief asked for first does pass; Kogge-Stone passes with 0.47 ns
more margin and 84 fewer cells, so it is the one implemented. Note the ripple
row: expressing the very same `+` as a module moves TNS from −107.66 to
−979.28 ns, which is ABC re-partitioning rather than arithmetic — the reason
the decision used WNS *and* TNS and why every number here is measured.
Cell counts are the Yosys `N cells` line; the 44,252 in §9/§10 is an STA-side
leaf-instance tally, so no area delta is claimed against it.

### 11.2 The change, and why it is that shape

```systemverilog
-  wire [XLEN-1:0] alu_add = alu_a + alu_b;
-  wire [XLEN-1:0] alu_sub = alu_a - alu_b;
+  wire [XLEN-1:0] alu_add, alu_sub;
+  add32 u_alu_add (.a(alu_a), .b(alu_b),  .cin(1'b0), .s(alu_add), .cout());
+  add32 u_alu_sub (.a(alu_a), .b(~alu_b), .cin(1'b1), .s(alu_sub), .cout());
```

SUB is `a + ~b + 1`, i.e. exactly `a - b`. ADD, SUB, comparisons, branch
conditions and PC-relative arithmetic keep their existing expressions; the
comparators (`slt`/`sltu`) were not touched. The `add32` module lives in the
same file because `scripts/eda/run_regression.js` compiles `riscv_core.sv` on
its own for the ISA test — a second file would not elaborate there.

The multiplier was not touched, no constraint was relaxed, and no PC buffering
was added: the brief's three exclusions hold, and the residual path (§11.4)
is the same loop with a shorter carry chain, not a re-timed front end.

### 11.3 Equivalence and functional evidence

| Check | Result |
|---|---|
| Adder probe, all three candidates | 12,017 checks, 0 errors |
| `tb_isa` before / after the change | 47/47 PASS / 47/47 PASS |
| `tb_alu_arith` (new) before / after | 52/52 PASS / 52/52 PASS |
| `tb_alu_arith` vs carry-in-dropped mutant | 8 of 52 fail — the bench discriminates |
| Full regression | **31/31 PASS, exit 0** (was 30/30) |

The new bench sets 12 operand pairs chosen for carry behaviour (all-zero,
all-propagate, all-generate, signed-overflow edges, byte/nibble boundaries,
alternating patterns) and checks ADD/SUB/SLT/SLTU against values it computes
itself, plus `blt`/`bgeu` taken-ness and `auipc`/`jal` PC-relative results. It is
now a permanent test, so the arithmetic has a standing equivalence guard rather
than a one-off comparison.

### 11.4 What replaced the path, and what is *not* claimed

The worst `sys_clk` path is the same loop — `core.pc[2]` → `alu_a` mux →
`alu_out[0]` → `mem_misaligned`/exception → `pc_next` → `core.pc[31]` — now 55
cells instead of 57, **16.9652 ns** with **+2.8241 ns** slack. The overall WNS
(+1.8265 ns) is no longer a clocked datapath at all: it is a `max_delay` path in
the JTAG/CDC group (required 1.8893 ns, actual 0.0628 ns).

Not claimed:

* **No clock tree, no parasitics.** Same ideal-clock, no-SPEF model as every
  number in this series — this is a synthesis-level result.
* **Design-rule violations remain**: 3,083 rows (3,002 distinct pins) on 94
  nets, against 3,071 before. Audited in
  `reports/ELECTRICAL_DRV_AUDIT_2026-11-29.md` (RUN-0031): 1,760 are macro
  `addr0`/`addr1`/`wmask0` pins against a **0.04 ns** limit that only a
  one-pin-per-driver `buf_16` nominally meets (zero margin, no wire load), so
  ordinary buffering cannot close them; the remaining 1,242 are unbuffered
  fanout-23–87 standard-cell nets, which fanout splitting can close.
  Pre-existing, not setup, not caused by this change.
* **Margin is 2.82 ns on the core group**, i.e. 14 % of the period; just under
  2.83 ns of further degradation would reopen it.
* 50 MHz is met; nothing above 50 MHz was measured.

## 12. Evidence index

`research/runs/RUN-0027-timing-closure-2026-11-27/`

* `README.md` — scope, commit, tool versions, commands, exit statuses
* `commands.jsonl` — one record per command with exit status
* `logs/prefix/` — baseline endpoint enumeration (netlist hash recorded)
* `logs/postfix/` — post-fix enumeration, same script and SDC
* `logs/sta_postfix_v1_run.txt`, `logs/sta_postfix_v1_full.log` — the first
  post-fix run, where the 909-load net appeared; kept as a negative result
* `logs/sta_postfix_v2_run.txt` — the final STA gate run
* `logs/regression_postfix.txt` — full regression
* `tb_muldiv_sign.v`, `prefix_rtl/riscv_core.sv` — equivalence bench and the
  published core it was compared against
* `artifacts/has_soc_gate_prefix.v.gz` — archived baseline netlist

Follow-up runs: `research/runs/RUN-0028-sram-bank-select-2026-11-27/` (bank
select, §9), `research/runs/RUN-0029-mul-attribution-2026-11-27/` (MUL
attribution, §10 — negative result, no RTL change) and
`research/runs/RUN-0030-alu-adder-2026-11-27/` (ALU adder, §11 — the change
that closes 50 MHz setup). RUN-0030 carries `README.md`, `manifest.json`,
`commands.jsonl`, the three candidate sources and variants, the probe bench and
its 12,017-check log, the carry-in-dropped negative control, `logs/synth_*`,
`logs/sta_*`, `logs/sysclk_path.log`, `logs/postfix/` and the 31/31 regression
log.
