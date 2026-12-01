# RUN-0036 — Measured Results

Baseline commit `90b974f` (RUN-0035). Inputs are read-only: RUN-0032 netlist /
SDC / libraries, RUN-0034 `pdn1/pdn_macro.odb`, RUN-0033 `leg1/cts_legal.odb`
for comparison only. All timing uses `estimate_parasitics -placement` with
`sky130hd/setRC.tcl`, `clk` 20 ns, the same macro Liberty as RUN-0033, before
and after. Coordinates in the tables are DEF microns unless stated.

## 1. The PDN-first rebuild

| stage | tag | instances | area (µm²) | WNS (ns) | TNS (ns) | placement | PG |
|---|---|---:|---:|---:|---:|---|---|
| RUN-0034 input (floorplan + PDN, no cells placed) | `p0` | 44,740 | — | — | — | unplaced | VDD/VSS connected, 160/160 macro PG |
| place on PDN | `p1` | 44,740 | 23,086,526 | **−60.19** | −199,755 | **legal** | **PASS**, 0 shorts |
| repair_design + re-place (pre-CTS) | `p2b` | 122,471 | 23,970,691 | −15.39 → **−19.21** | −11,830 → −17,539 | **legal** | **PASS**, 0 shorts |
| CTS on the repaired, PDN-complete DB | `cts1` | 124,399 | 23,996,672 | **−18.86** | −16,893 | **legal** | **PASS**, 0 shorts |
| post-CTS repair_design + DPL only | `rep2` | 150,875 | 24,311,117 | **−15.13** | **−12,616** | **legal** (2 passes) | **PASS**, 0 shorts |

Two independent confirmations that the flow order was the Phase 6 blocker:

- The PDN-complete floorplan database has **44,660 unplaced standard cells and
  0 block obstructions** (`logs/01_probe.log`): the straps are special-net
  geometry, not placement blockages, so cells must be placed around them by the
  placer, and the PDN must exist first. It does: `check_power_grid` on VDD and
  VSS passes *before* any cell is placed.
- Placing 150k cells on that grid keeps both nets connected
  (`PSM-0040 All shapes on net VDD/VSS are connected` in `p2b`, `cts1`, `rep2`),
  whereas RUN-0035's PDN overlay onto an already-placed database produced 431
  shorts against 123 instances.

The pre-CST `p1` WNS (−60.19 / TNS −199,755) reproduces RUN-0032's own
post-place state (−62.27 / −202,361) within 3 %, so the PDN-first placement is
electrically equivalent to the earlier PDN-free one.

### Two failed attempts in this workstream (preserved, not swept away)

1. `p2` (`logs/03_repair_replace.log`): after repair_design the resizer's cell
   set included the sky130 **probe cells** (`probe_p_8`/`probec_p_8`), 200
   instances, whose PG pins extend outside the cell body
   (`logs/07_shorts_probe.log`: `probec_p_8` VGND pin 1.17 µm below the cell
   origin). Placed normally they overlap the neighbouring rail, and
   `check_power_grid` reported **276 PSM-0043 shapes against 104 instances**.
   The 77,648 genuinely inserted buffers had **unconnected PG pins** as well,
   because `global_connect` had only been applied at PDN time. Fix: exclude the
   probe cells from the resizer (`set_dont_use`) and re-apply the block's global
   connection rules after insertion. Result: `p2b`, 0 shorts, 0 probe cells.
2. `rep1` (`logs/05_postcts_repair.log`): the post-CTS stage re-ran
   `global_placement`. That moves the CTS buffers and destroys the clock tree:
   WNS went **−15.12 → −27.00 ns** and TNS **−12,611 → −19,372**. Fix:
   detailed placement only (`rep2`, `logs/05b_postcts_repair.log`), which keeps
   the tree and converges in two passes. `rep1` is rejected and kept as
   evidence.

## 2. What the physical repair bought

| metric | RUN-0033 `leg1` (post-CTS, no PDN) | RUN-0036 `cts1` (post-CTS, PDN) | RUN-0036 `rep2` (post-CTS repair, PDN, legal) |
|---|---:|---:|---:|
| WNS | −25.02 ns | −18.86 ns | **−15.13 ns** |
| TNS | −21,829.40 ns | −16,893.10 ns | **−12,615.57 ns** |
| instances | 124,184 | 124,399 | 150,875 |
| design area | 23,992,236 µm² | 23,996,672 µm² | 24,311,117 µm² |
| placement | legal | legal | legal |
| PDN | none | connected | connected |

- Against the Phase 5/6 baseline the same-constraint WNS improves by
  **+9.89 ns** (−25.02 → −15.13) and TNS by **+9,214 ns** (−21,829 → −12,616).
- The last step costs **+26,476 cells and +314,445 µm² (+1.31 % area)** for
  **+3.73 ns of WNS** and **+4,278 ns of TNS** on top of `cts1`.
- Every number is placement-parasitic estimated timing, not routed/extracted.

## 3. Routing prerequisites and the global-route result

`logs/06_route.log`, gate printed before any routing:

| prerequisite | result |
|---|---|
| placement legality (`check_placement`) | **PASS** |
| VDD grid (`check_power_grid -net VDD`) | **PASS** |
| VSS grid (`check_power_grid -net VSS`) | **PASS** |
| power/ground nets in the database | 4 |
| track grids (`getTrackGrids`) | 6 |
| pin access checker | **UNAVAILABLE** in this build (`check_pin_access` does not exist) |

Global route was then run once, `-congestion_iterations 10`:

| result | value |
|---|---|
| outcome | **GRT-0116: finished with congestion** (not routed to zero overflow) |
| nets routed | 155,535 |
| total wirelength | 29,535,870 µm |
| overall demand / resource | 3,765,039 / 13,225,007 (**28.47 %**) |
| residual congestion (total) | **1,057,399**, max horizontal 16, max vertical 18 |
| by layer | met1 122,962 · met2 627,654 · met3 21,453 · met4 269,848 · met5 15,482 |
| layer usage | met1 31.05 %, met2 37.05 %, met3 19.07 %, met4 21.52 %, met5 15.99 % |
| artifacts | `physical/grt/congestion.rpt` (3.7 MB); **no** routed DB/DEF — `global_route` did not complete |
| timing after the attempt | unchanged estimate: −15.13 / −12,616 ns (still placement parasitics; no SPEF) |

So the database is routable in the sense that the router runs, assigns tracks to
every net and produces a congestion map, but it does **not** converge: congestion
is concentrated on met2 (59 % of the residual) and met4 (26 %), while average
utilization is only 28 %. No detailed route, no extraction, no DRC was run and
none is implied.

A first attempt of this same stage used `-congestion_iterations 40` and was
stopped at iteration 13/40 for wall-clock time; its log was overwritten by the
10-iteration run, which is a fidelity loss this run records rather than hides.
The stop point is evidence that it had not converged within 13 iterations either.

A second, earlier attempt never routed at all: it closed the gate on its own
probe bug — `getTech getTracks` does not exist in this build, so the script
reported `tech_tracks=0` (`logs/06a_track_probe.log` shows the block exposes 6
track grids). That run is recorded as blocked, not routed.

## 4. Where the cone actually is (stage 7, post-repair database)

`audit/path_classes_p7.json` over the final database's 400 worst paths:

| metric | p50 | max |
|---|---:|---:|
| stages | 76 | **82** |
| buffers in path | 32 | 38 |
| cell delay | 32.08 ns | 33.70 ns |
| net delay | 0.68 ns | 0.78 ns |
| start→end distance | 694 µm | 1,215 µm |
| clock insertion / skew | 6.04 ns / −0.00 ns | — |

All 400 paths are flop→flop, 98 % cell delay, and the worst path is
`_54186_/Q → _66264_/D` with RTL-named nets `core.ir[19]` and
`core.div_a_mag[0]` (`audit/path_gates.js`). Reading the tracked RTL against
that: `ir` flop → register-file read mux (`rs1_val`) → **32-bit
two's-complement negate `-rs1_val` for `div_a_mag`** → `div_dividend` flop, with
the resizer's 4 buffers after the negate. So the Phase 6 cone did not disappear:
it moved from one deep serial chain to another, and the dominant structure is
the divider's magnitude negation computed in the same cycle as the register-file
read, not the ALU comparator.

## 5. RTL candidates (workstream 3)

Two candidate structures were generated from the tracked RTL, unit-tested where
they have standalone logic, synthesised with the project's exact template and
measured with identical SDC/liberty. **Neither is integrated**: the tracked RTL
is unchanged.

### Candidate A — shared log-depth comparator (`cmp32`)

The tracked RTL writes five behavioural comparisons (`alu_slt`, `alu_sltu`,
`cmp_eq`, `cmp_lt`, `cmp_ltu`) plus `div_sub`; a long alternating
`a21oi`/`o21ai` chain is also the signature of a serial comparison, so this was
the first hypothesis. Replaced by one `cmp32` (`a < b` is the borrow of
`a - b` on the existing Kogge-Stone `add32`; signed compare flips the sign bit
first).

| check | result |
|---|---|
| variant generated from tracked RTL | 2 replacements, `cmp32` appended, `rtl/riscv_core_cmp.sv` sha256 `5d085001…` |
| unit test (`tb_cmp32.sv`, iverilog) | **201,299 checks, 0 errors** |
| synthesis, identical template | baseline 44,660 cells / variant 44,773 cells (+113) |
| STA, identical SDC/liberty | baseline **WNS +1.8265 ns, TNS 0.00** (matches RUN-0030 exactly) |
| | variant **WNS +0.1854 ns, TNS 0.00** |

**Verdict: rejected.** The change makes the worst ideal-wire path 1.64 ns worse
and adds area. The baseline worst path starts at `jtag_tdi`/`jtag_tck`; the
variant's worst path becomes a new flop→flop path (`_64892_/CK → _79169_/D`).

### Candidate B — log-depth divider magnitude negate (`divneg`)

Targets the cone stage 7 actually found: replace `-rs1_val` / `-rs2_val` with
`~x + 1` on the existing `add32`. Function, cycle and latency are unchanged
(`div_a_mag` is still a combinational wire feeding the S_EXEC latch).

| check | result |
|---|---|
| variant `rtl/riscv_core_divneg.sv` | 1 replacement, sha256 `32116dd2…` |
| synthesis | 44,993 cells (+333 vs baseline) |
| STA | **WNS +1.0292 ns** vs baseline +1.8265 ns |

**Verdict: rejected for integration.** It also lowers ideal-wire WNS.

### Why both ideal-wire verdicts are weak evidence, and what they do show

Both changes reduce logic depth in the cone that is physically critical, yet
both worsen *ideal-wire* WNS. That metric's limiter is the JTAG input path
(`jtag_tdi`/`jtag_tck`, +1.8265 ns), not the divider; adding gates anywhere
creates new worst paths elsewhere and moves the number without resolving the
physical cone. The RUN-0030 protocol therefore cannot adjudicate this cone. The
defensible statement is narrow: under identical synthesis and constraints, both
structures are **worse on the mapped design's WNS**, so neither can be
recommended on this evidence. The next experiment must measure the divider cone
in the physical flow (place-level STA with the variant netlist), where the 82
stages and 32 buffers are visible.
