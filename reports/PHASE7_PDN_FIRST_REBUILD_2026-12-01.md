# Phase 7 — PDN-First Physical Rebuild, Routing Readiness, RTL Candidates

Date: 2026-12-01
Baseline: `90b974f` (RUN-0035). Evidence bundle:
`research/runs/RUN-0036-phase7-2026-12-01/`.
No SDC, timing exception, Liberty, PDK, floorplan or macro-placement change; no
RTL integration; no routed/DRC/LVS/IR/signoff claim.

## What Phase 6 left and what Phase 7 had to settle

Phase 6 ended with a legal post-CTS database at WNS −25.02 ns, a measured
−11.18 ns recovery from one `repair_design` pass, and one hard blocker: the
verified platform PDN could not be added on top of a placed database (431
shorted shapes against 123 instances). Its recommendation was a PDN-first
rebuild, then routing, then the 82-stage cone.

Phase 7 answered three questions with measurement: does PDN-first produce a
valid checkpoint, what does the repair buy once the database is routable, and is
the remaining cone fixable in RTL.

## 1. PDN-first rebuild works, and every checkpoint keeps power connected

The decisive fact is in the input database itself: RUN-0034's PDN-complete
floorplan holds **44,660 unplaced standard cells and 0 block obstructions**
(`logs/01_probe.log`). The straps are special-net geometry, not placement
blockages, so cells must be placed around them — which is only possible if the
PDN exists first.

| stage | instances | area (µm²) | WNS | TNS | legal | PG |
|---|---:|---:|---:|---:|---|---|
| place on PDN (`p1`) | 44,740 | 23.09 M | −60.19 ns | −199,755 ns | yes | **0 shorts** |
| repair + re-place (`p2b`) | 122,471 | 23.97 M | −19.21 ns | −17,539 ns | yes | **0 shorts** |
| CTS (`cts1`) | 124,399 | 24.00 M | −18.86 ns | −16,893 ns | yes | **0 shorts** |
| post-CTS repair + DPL (`rep2`) | 150,875 | 24.31 M | **−15.13 ns** | **−12,616 ns** | yes | **0 shorts** |

`p1`'s −60.19 / −199,755 reproduces RUN-0032's PDN-free post-place state
(−62.27 / −202,361) within 3 %, so the rebuild is electrically equivalent to the
earlier flow rather than a different design.

Versus the Phase 5/6 baseline (`leg1`, post-CTS, no PDN, −25.02 / −21,829 ns):
**+9.89 ns WNS and +9,214 ns TNS** at identical constraints, for +26,476 cells
and +1.31 % area. Every number is `estimate_parasitics -placement`.

## 2. Two flow bugs, found and fixed by measurement (both preserved)

1. **Probe cells used as buffers.** The first repair attempt produced 276
   PSM-0043 shorts against 104 instances. The diagnostics
   (`07_shorts_probe.tcl`, `08_master_hist.tcl`) showed the flagged instances
   were the resizer's `probe_p_8`/`probec_p_8` cells, whose PG pins extend
   outside the cell body (VGND 1.17 µm below the cell origin), so they overlap
   the neighbouring rail. The 77,648 real buffers also had unconnected PG,
   because `global_connect` had only run at PDN time. Fix: `set_dont_use` the
   probe cells and re-apply the block's global connections after insertion.
2. **Global re-placement after CTS.** The first post-CTS repair stage re-ran
   `global_placement`, which moves the CTS buffers and destroys the clock tree:
   WNS −15.12 → −27.00 ns, TNS −12,611 → −19,372. Fix: legalize with detailed
   placement only; two passes reach a clean `check_placement`.

Both rejected artifacts stay in the run with their logs.

## 3. Routing readiness passes; global route does not converge

The gate (legality, VDD, VSS, 6 track grids) passes on `rep2`. Pin access was
**not** checked — this build has no `check_pin_access`, and the stage prints
`UNAVAILABLE` rather than implying success.

Global route then ran once with a 10-iteration budget:

| result | value |
|---|---|
| outcome | **GRT-0116, finished with congestion** |
| nets routed | 155,535 |
| total wirelength | 29,535,870 µm |
| overall demand / resource | 28.47 % |
| residual congestion | **1,057,399** (max H 16 / max V 18) |
| where | met2 627,654 · met4 269,848 · met1 122,962 · met3 21,453 · met5 15,482 |

Average utilization is only 28 %, so the problem is localized hot spots, not a
globally full design. No routed database was written, no extraction, no DRC.
An earlier attempt at 40 iterations was stopped at 13/40 for wall-clock time and
its log was overwritten by the 10-iteration run; that fidelity loss is recorded
in `RESULTS.md` rather than hidden.

## 4. The remaining cone is the divider, not a comparator

Post-repair path classes (`audit/path_classes_p7.json`) over the 400 worst
paths: 76–82 stages, 32–38 buffers, 98 % cell delay, all flop→flop. The worst
path is `_54186_/Q → _66264_/D` and carries the RTL nets `core.ir[19]` and
`core.div_a_mag[0]`:

```
ir flop -> register-file read mux (rs1_val) -> -rs1_val (32-bit negate)
        -> div_dividend flop
```

So the Phase 6 cone did not vanish; the dominant structure is the divider's
single-cycle magnitude negation sitting behind the register-file read mux.

Two candidate RTL structures were generated from the tracked RTL and measured
with the project's exact synthesis template and STA (baseline re-measured in the
same flow: WNS +1.8265 ns, matching RUN-0030 exactly):

| candidate | functional | cells | ideal-wire WNS | verdict |
|---|---|---:|---:|---|
| A `cmp32` log-depth comparator | 201,299 checks, 0 errors | 44,773 (+113) | +0.1854 ns | rejected |
| B `divneg` log-depth negate | function/latency unchanged | 44,993 (+333) | +1.0292 ns | rejected |

Both reduce depth in the physically critical cone yet both lower ideal-wire
WNS, because that metric's limiter is the JTAG input path
(`jtag_tdi`/`jtag_tck`), not the divider. The RUN-0030 protocol therefore cannot
adjudicate this cone; the defensible statement is that neither structure can be
recommended on this evidence. Nothing was integrated.

## 5. Highest verified stage and blockers

**Verified:** a legal, PDN-connected, post-CTS, post-repair database at
WNS −15.13 ns / TNS −12,616 ns (150,875 instances), plus a global-route attempt
with a quantified congestion map.

**Blockers, in order:**

1. **Congestion on met2/met4** prevents a completed global route. The next
   physical step is to reduce local demand — the 70,455 routing blockages from
   the PDN, the 1,651 clock nets and the macro pin density are the candidates to
   measure, not to guess about. Then re-run global route with a larger budget
   and only then attempt detailed route.
2. **The 82-stage divider cone** is the remaining timing target. The next RTL
   experiment must measure the cone in the *physical* flow (place-level STA with
   the variant netlist), because ideal-wire STA cannot see it.
3. **Pin access** is unverified in this build; detailed routing will need a
   build that exposes a pin-access check.

## Recommendation for Phase 8

1. Attack congestion with measurement: report per-region overflow from
   `congestion.rpt`, attribute it to PDN blockages vs macro pin access vs clock
   nets, and change exactly one thing.
2. Re-run global route to zero overflow, then attempt detailed route on the
   resulting database — only then does extraction/DRC make sense.
3. Evaluate the divider cone in the physical flow, not in ideal-wire STA.
