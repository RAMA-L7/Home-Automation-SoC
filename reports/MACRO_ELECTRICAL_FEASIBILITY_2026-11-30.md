# Macro Electrical Feasibility — sky130 SRAM, 0.04 ns Limit and Physical Readiness

Status: post-deadline research (original deadline 2026-11-28T12:17:36Z).
Baseline preserved: `920d9b4`; this work is additive and reversible.
Evidence bundle: `research/runs/RUN-0032-macro-feasibility-2026-11-30/`.

This report answers four questions with evidence, separated into what was
measured and what is inferred:

1. Where does the 0.04 ns `max_transition` on the SRAM macro pins come from?
2. Is it a physical limit or a library-model artifact?
3. Do the macro views we would place physically actually match the netlist?
4. What happens when the current netlist is placed with the real macro?

Everything below uses the same inputs: netlist `build/sta/has_soc_gate.v`
(sha256 `474922a0…`), 50 MHz `sys_clk` (20 ns), sky130hd standard cells.

---

## 1. Origin of the 0.04 ns limit — measured

The pinned PDK macro Liberty
(`libs.ref/sky130_sram_macros/lib/sky130_sram_2kbyte_1rw1r_32x512_8_TT_1p8V_25C.lib`,
15,916 bytes) contains:

```liberty
/* slew_derate_from_library : 1 ; */
...
index_1 ("0.00125, 0.005, 0.04") ;
```

i.e. the characterization grid has exactly **three** input-slew points and the
largest is 0.04 ns. The same file separately declares

```liberty
default_max_transition : 0.5 ;
```

while three pins (`addr0`, `addr1`, `wmask0`) carry

```liberty
max_transition : 0.04 ;
```

So within one library, the pin-level limit (0.04) is **arithmetically equal to
`slews[-1]`**, not to the library default (0.5). That is the signature of a
generator writing "the largest slew I characterized" into `max_transition`,
not of a silicon specification.

Measured across every SRAM macro Liberty in the pinned PDK — all of them, not
just the one we use — the same 0.04 appears. This rules out a per-macro
mistake; it is a generator convention.

## 2. Is it a physical limit? — no, a library artifact

Authoritative upstream sources (all consulted 2026-11-30):

* **OpenRAM issue #298** ("max_transition is set to the largest characterized
  slew") documents `index_1("0.00125, 0.005, 0.04")` as the source of the
  0.04 value and was closed by **PR #306**, commit
  `3cbe56ad50021d441fb203e89acca66c44f376da` (merged 2026-10-16), which emits
  `max(OPTS.max_transition, slews[-1])` — i.e. the 0.5 ns default whenever the
  characterization grid is coarser than the specified limit.
* **OpenROAD resizer** already refuses to chase the value: error `RSZ-0090`
  (reported in OpenLane #1982) states that the best achievable transition on
  these pins is ~0.069–0.098 ns and warns the limit cannot be met even by the
  optimiser.
* **RustEDA** documents the same artifact and ships a build step that strips
  those three attributes from a derived copy.

Measured in this project (RUN-0031 `logs/probe_slew.log`, 7 drivers × 9
fanouts, 0.01 ns input transition, zero wire load): every clock buffer
(`clkbuf_1/2/4/8/16`) violates 0.04 ns at **every** fanout including 1;
`buf_16` passes only at fanout 1; `inv_16` passes at fanout ≤ 2. A limit that a
single load cannot meet is not a placement or buffering problem.

Classification: **library-model defect with an upstream fix that post-dates
the pinned PDK**, not a physical constraint and not something RTL, floorplan or
buffering can satisfy. The pinned PDK (`volare` version
`0fe599b2afb6708d281543108caf8310912f54af`) predates PR #306.

## 3. What was done about it — reversible, documented

No PDK file was edited. A derived Liberty copy lives in the evidence bundle:

| file | sha256 |
|---|---|
| source `…_TT_1p8V_25C.lib` | `8656384775f5e10b44bed97b7193dd3188ce8cd60b7c8e02a5a4ad9e35ed03ba` |
| derived `…_TT_1p8V_25C_derived.lib` | `0ecbaab921c7bbfe6e46b8bedd4df2a7eb1ffbd37692271a1291705be44bf13d` |

The only change is `max_transition : 0.04;` → `0.5;` on `addr0`, `addr1`,
`wmask0` (3 occurrences), matching both the file's own `default_max_transition`
and the upstream fix's behaviour. The derived copy is used **only** in the
RUN-0032 physical run; the PDK directory is untouched and the shipped library
is still what synthesis/STA baselines used.

Both results are reported: as-shipped (0.04) and derived (0.5), so the effect of
the deviation is visible rather than assumed.

## 4. Macro view compatibility — measured, pin level

`audit/macro_views.js` compares the real views against the netlist and the
placeholder LEF the old flow used. Result (`audit/macro_views.json`):

| property | LEF | Liberty | Verilog | Netlist |
|---|---|---|---|---|
| master name | `sky130_sram_2kbyte_1rw1r_32x512_8` | same | same | 80 instances |
| size | 683.1 × 416.54 µm, `CLASS BLOCK` | — | — | — |
| signal pins | 123 | 11 buses/pins | 11 ports | 11 ports per instance |
| addr0 / addr1 | 9 / 9 | 9 / 9 | 9 / 9 | 9 / 9 |
| din0 / dout0 / dout1 | 32 / 32 / 32 | 32 / 32 / 32 | 32 / 32 / 32 | 32 / 32 / 32 |
| wmask0 | 4 | 4 | 4 | 4 |
| power | `vccd1`, `vssd1` (`USE POWER/GROUND`) | `pg_pin` | — | not connected |

Checks: same cell name, every LEF signal pin present in Liberty, every netlist
port present in the LEF, all widths equal, 80 instances, GDS and functional
Verilog model present. The only asymmetry is the power pins, which are `pg_pin`
entries in Liberty and are not connected in the gate netlist — they must be
handled by the PDN stage, not by `repair_design`.

**Why `physical/` uses placeholders.** The archived 2026-11-25 netlist
instantiated abstract masters `sram` (with `araddr`/`din`/`dout` AXI-style
ports, 172 pins) and `boot_rom`; no PDK macro has those ports, so placeholder
LEFs sized 5427×4497 µm etc. were the only way to place them. The current
netlist is different: `sram_macro_wrap` instantiates the real
`sky130_sram_2kbyte_1rw1r_32x512_8` 80 times (64 TCM + 16 SRAM banks) and the
boot ROM is flattened to logic. The placeholders are therefore **obsolete, not
wrong for their time**, and the current flow uses the real abstract.

## 5. Physical run with the real macro

Flow: `physical/01_floorplan.tcl` → `02_place.tcl` → `03_repair.tcl` →
`04_cts.tcl`, 10 × 8 macro grid (683.1 + 20 µm channels), die 7300 × 5000 µm,
standard cells in the band above the macros. PDN is deliberately omitted: the
macro power pins are `vccd1`/`vssd1`, not `VPWR`/`VGND`, so `pdn.tcl` from the
sky130hd platform does not apply unchanged.

Measured stage results are in `physical/RESULTS.md` and the run logs. Headline:
the real macro integrates and places legally, but at 20 ns the placed design is
**not timing-feasible** (pre-repair WNS −62.27 ns, TNS −202,361 ns), and the
macro input pins still violate the *relaxed* 0.5 ns slew limit by up to 200×
(worst `addr1[6]` slew 115.75 ns). This is the important result: fixing the
library attribute is necessary but nowhere near sufficient. The physical
blocker is interconnect to 80 far-flung banked macros, i.e. an architecture and
floorplan problem (bank locality, registered macro inputs, hierarchical
placement), not a Liberty-number problem.

### 5.1 Fanout splitting — prototype and broad application

The RUN-0031 probe prototyped the mechanism (one buffer per load cannot meet
0.04 ns; buffer chains/fanout trees help the standard-cell class). Instead of
hand-rewriting the 5.8 MB netlist, the placed database was handed to
OpenROAD's resizer, which is the general form of the same idea:

| metric | placed | after `repair_design` |
|---|---|---|
| buffers inserted | — | **77,788** in 7,664 nets |
| nets ≥ 64 pins | 63 | **2** (clock nets only) |
| max data-net fanout | — | ≤ 63 |
| max-slew rows | 21,335 | **1,418** (1,370 macro, 48 std-cell) |
| max-cap rows | 7,481 | **0** |
| area | 23,086,526 µm² | 23,971,059 µm² (+3.8 %) |

Fanout histograms (same placement, `audit/def_fanout.js`):

| bucket | placed | repaired |
|---|---|---|
| 2 pins | 31,973 | 107,509 |
| 3–7 | 14,946 | 17,439 |
| 8–15 | 2,484 | 2,299 |
| 16–31 | 123 | 111 |
| 32–63 | 93 | 110 |
| ≥ 64 | 63 | 2 |

So the fanout-splitting idea is broadly applicable and effective for every
standard-cell net — it is exactly what the resizer did, at 1.7× the instance
count. It is **not** applicable to the macro-pin class: after 77,788 buffers the
1,370 macro pins still violate 0.5 ns because their problem is path delay from
distant banks, not fanout at the pin.

### 5.2 CTS

CTS built on the repaired database: 125 clock nets, `clkbuf_2/4/8`,
−2.04 ns setup skew, WNS −15.34 ns / TNS −11,090 ns (propagated clock,
placement parasitics). Post-CTS legalization did not complete in this run
(`detailed_placement` on 122k instances stalled without log output for 13 min
and was stopped), so there is no legal post-CTS database, no routing, no SPEF,
and no signoff claim.

## 6. Readiness matrix

See `physical/READINESS_MATRIX.md` for stage-by-stage status with the exact
command and evidence for each row.
