# RUN-0031 — electrical design-rule audit of the 50 MHz mapped netlist

Date: 2026-11-29. Input: the RUN-0030 build (`build/sta/has_soc_gate.v`, sha256
`474922a0…`) and its design-rule report
(`…/RUN-0030-…/logs/postfix/design_rules.rpt.gz`, sha256 `8f521055…`). Same SDC
(`6abd7b41…`), same libraries, OpenSTA 3.1.0.

**Question.** The timing work ended with an open, unexplained number: 3,083
max-slew/max-capacitance violations, described as "pre-existing, dominated by
`sram_macro_wrap addr*`". This run answers what they are, which nets cause them,
and whether the physical flow can currently see them.

**Result.** 3,083 violation rows resolve to **3,002 distinct pins on 94 nets**
(0 unresolved, so the report and netlist are the same build):

* **1,760** are SRAM/TCM macro input pins — `addr0[8:0]`, `addr1[8:0]`,
  `wmask0[3:0]` on 80 macro instances — every one against a **0.04 ns**
  transition limit declared on those three buses only.
* **1,242** are standard-cell pins on unbuffered high-fanout nets
  (`core.pc[10:2]`, `core.state[4]`, `core.shamt[3:0]`,
  `apb_bridge.wdata_q[0]`, `axi_ic.txn_sel[0]`, …), fanout 23–87.
* 61 of the 94 nets carry ≥64 loads from a single cell. There is no buffer tree
  anywhere in the netlist: Yosys maps, it does not insert buffers.

A controlled probe (`probe/`) shows the 0.04 ns limit is met **only one macro
pin per buffer**: every clock buffer (`clkbuf_1/2/4/8/16`) fails at every
fanout, and only `buf_16` at fanout 1 and `inv_16` at fanout ≤2 pass — and that
probe already excludes wire capacitance. So buffering can remove the
standard-cell class but cannot close the macro class in practice (≈1,760
buffers at zero margin); it needs a library/deviation decision rather than an
RTL change.

The probe also shows the report is a **floor**: a `din0` pin driven by a
`clkbuf_1` at 32 loads measures **3.3764 ns** and is not reported, because the
macro gives `din0`/`clk`/`csb`/`web` no explicit limit and OpenSTA does not
apply the library `default_max_transition` (0.5 ns) to them.

## Files

| Path | Contents |
|---|---|
| `audit/audit_drvs.js` | parses the gate netlist to bit level and joins it with the OpenSTA report |
| `audit/audit.json` | one record per net: driver, fanout, load mix, limit, worst slew/slack, sample pins |
| `audit/summarize.js` | groups the 94 nets into the families used in the report |
| `audit/summary.json` | machine-readable version of those tables |
| `probe/gen_slew_probe.js` | generates `drv_probe.v`: 63 (driver × fanout) nets over 7 driver cells + two `din0` control nets |
| `probe/drv_probe.v` | generated probe netlist |
| `logs/probe_slew.tcl` | reads the same libs, reports limits and the `din0` slew control |
| `logs/probe_slew.log` | full OpenSTA output |
| `logs/design_rules.rpt.gz` | copy of the audited report |
| `manifest.json` | sizes and sha256 for every file above |

## Commands (all exit 0)

```text
node research/runs/RUN-0031-…/probe/gen_slew_probe.js
wsl bash -lc "…sta …logs/probe_slew.tcl" > logs/probe_slew.log          # 2 runs:
                                                                        #  1) fanout sweep
                                                                        #  2) + din0 control
node research/runs/RUN-0031-…/audit/audit_drvs.js --netlist build/sta/has_soc_gate.v \
     --report logs/design_rules.rpt.gz --json audit/audit.json --std-lib … --macro-lib …
node research/runs/RUN-0031-…/audit/summarize.js audit/audit.json --json audit/summary.json
node research/runs/RUN-0031-…/make_manifest.js
```

`audit_drvs.js` was run twice: the first pass left 2,513 pins unresolved because
escaped identifiers (`\sram_inst.g_bank[0].u_macro`) and plain (non-escaped) net
names were not handled; after both fixes it resolves 3,083/3,083.

## Validity checks performed

* Every reported pin resolved to exactly one net (0 unresolved) — a mismatched
  or stale report would leave many.
* The probe's `clkbuf_1` @ 32 loads (3.38 ns) matches the `din0` path measured
  by `report_checks` (3.3764 ns) — the probe and the design flow agree.
* Macro pin counts match the netlist: 64 SRAM banks + 16 TCM banks × 9 `addr1`
  bits = 720, the same for `addr0`, and × 4 `wmask0` bits = 320.
* Driver directions come from the two Liberty files the STA gate reads, not
  from a name heuristic.

## Not claimed

No placement, CTS, SPEF, buffering experiment or signoff. The buffer-count
estimate in the report is arithmetic from the probe. The macro limit finding is
based on the shipped Liberty; no Spice/silicon data was used to challenge it.
