# RUN-0034 — macro PDN closure and locality experiment (Phase 5D)

Date: 2026-11-30
Baseline commit: `8f62588` (RUN-0032 and RUN-0033 preserved read-only)
Scope: PDN connectivity for all 80 SRAM macros on both nets, plus one controlled
macro-locality floorplan experiment. No RTL, SDC, Liberty, PDK or macro-electrical
changes. No routing, SPEF, DRC/LVS, IR or signoff is claimed.

## Result summary

| Item | Result |
|---|---|
| Platform PDN before macro connect | clean, PSM-0040 on VDD and VSS, 0/80 macro rails |
| Macro PG terminals on a net | **160 / 160** |
| Macros with power tied | **80 / 80** |
| Macros with ground tied | **80 / 80** |
| Added vias | 2,440 `M4M5_PR` (min 15 per macro per net) |
| Shorts (independent geometry check) | **0** |
| OpenROAD `check_power_grid` | VDD pass, VSS pass |
| Split-band locality alternative | **rejected**: median 4,750 µm vs 2,017 µm baseline |

## Why the 5C strap approach was not reused

RUN-0033 `pdn1` assigned VDD to the macro's `vssd1` rail column and then arrayed
`via5_6_*` every 27.2 µm, which landed in opposite-net met5 stripes (PSM-0043
shorts, PSM-0069 fail). Re-running pdngen's macro grid cannot be fixed by offset:
the macro's met4 rail pitch is not commensurate with the core met4 pitch, so some
rail columns always coincide with opposite-net core stripes.

## What was measured before choosing the geometry

- Macro LEF rails (local µm, R0):
  - `vccd1` met4 left rail x 4.76–6.50, y 4.76–411.78; right rail x 676.60–678.34.
  - `vssd1` met4 left rail x 1.36–3.10, y 1.36–415.18; right rail x 680.00–681.74.
- Core met4 grid is **clipped around macros** (only short segments inside the
  20 µm channels), so no met4 strap can reach the grid inside the macro band.
- Any met4 strap at a rail x collides with opposite-net core met4 segments in
  the channels (e.g. VDD x 104.76–106.50 vs VSS segment 104.31–105.91).
- met5 is continuous across the band: VDD at y = 38.08 + 27.2k, VSS at
  y = 24.48 + 27.2k, and is connected to the core grid outside the band.
- Platform `pdngen` emits 364,006 `+ SHAPE DRCFILL` shapes across both nets and
  the whole die. Density fill is not connectivity and can short arbitrary added
  geometry, so it is removed in this run and must be regenerated after routing.

## Chosen construction

`scripts/inject_macro_pdn.js`:
1. parses macro placements and met5 stripe centres per net;
2. removes `DRCFILL` shapes;
3. appends `NEW met4 0 + SHAPE STRIPE ( x_rail y_stripe ) M4M5_PR` for every
   crossing of a macro met4 rail with a **same-net** met5 stripe;
4. inserts those items inside the existing VDD/VSS routing statement (before its
   terminating `;`).

No net-blind via arrays and no new same-layer straps, so no opposite-net contact
is possible by construction.

## Verification

Two independent checks, both passing:

1. `audit/verify_macro_pdn.js` — re-parses the produced DEF (does not trust the
   injector) and requires per macro: every via inside the pin's rail rectangle,
   every via inside a same-net met5 stripe, no via inside an opposite-net met5
   stripe, no shared VDD/VSS via point, no via inside the opposite rail.
   Output: `audit/pdn_verify.json` — `160/160`, `shorts` all zero, `PASS`.
2. OpenROAD `physical/02_pdn_check.tcl` — reads the DEF, counts macro PG iterms
   with a net, runs `check_power_grid` on both nets, writes the ODB.
   Log: `logs/pdn_check.log` — `160 / 160`, `PSM-0040` on VDD and VSS.

Note: the DEF net header already lists `( * vccd1 )`, so the 160/160 iterm count
is a netlist check. Physical contact is established by check 1, which validates
via coordinates against the LEF rail rectangles and met5 stripes.

## Locality experiment (rejected)

Transform: four macro rows bottom, four top, 1,308 µm standard-cell band in the
middle, same die. Implemented twice:

- `03_splitband_legal.tcl` (GP → DPL → repair → GP → DPL):
  GP1 498 s; DPL reported padding-check violations (`DPL-0033`);
  after repair WNS −214.32 ns, TNS −324,153 ns; second GP aborted at 237%
  utilization (`GPL-0301`). Log: `logs/splitband_legal.log`.
- `03b_splitband_place.tcl` (GP → DPL, no repair, actually completed):
  WNS −7,104.69 ns, TNS −10,217,676 ns; measured locality median 4,750 µm,
  p95 8,856 µm, max 11,669 µm vs baseline (5C repaired DB) median 2,017 µm,
  p95 5,259 µm, max 8,285 µm. Log: `logs/splitband_place.log`,
  CSV: `audit/splitband_locality.csv`.

The split-band floorplan does not shorten driver→pin distance with this build's
placer; it doubles the median and collapses timing. It is rejected as an
alternative and the baseline floorplan remains the reference.

## Bundle contents

- `physical/physical_config.tcl` — inherits 5B libs/netlist/SDC; reads 5B/5C DBs
  read-only; writes under `physical/$PHYS_TAG`.
- `physical/01_pdn_platform.tcl` — platform PDN, PSM check, `pdn_platform.def/odb`.
- `scripts/inject_macro_pdn.js` — rail-via injection.
- `physical/02_pdn_check.tcl` — OpenROAD validation, `pdn_macro.odb`.
- `audit/verify_macro_pdn.js`, `audit/pdn_verify.json`, `audit/pdn_inject_stats.json`.
- `audit/pdn_layer_probe.js`, `audit/pdn0_layers.json` — met4/met5 geometry probe.
- `scripts/shift_macro_rows.js`, `audit/splitband_shift.json` — floorplan transform.
- `physical/03_splitband_legal.tcl`, `physical/03b_splitband_place.tcl`,
  `physical/04_splitband_locality.tcl` — locality experiment and measurement.
- `logs/*.log` — full tool output for every stage.
- `physical/pdn0/`, `physical/pdn1/`, `physical/splitband/` — DEF/ODB artifacts.

### Artifact hashes (sha256)

```
46c7ae4b4f3f5f428edf40e379ff719d108d8c9fb9c1490e68294dc6fdb4b294  physical/pdn0/pdn_platform.def
e58d05c024bed988b3c9df563df639d547a6afbb54aa01c68c90b6fbc32047fc  physical/pdn1/pdn_macro.def
16a3b0a721deae24157b0d4da9bcc18a87be39c9d6b0145e1f431132f06c0961  physical/pdn1/pdn_macro.odb
2f441fd727a281b84a17c5e3c3ba7fdd4ce9f3ddf851162ca2182347045c52fe  physical/splitband/splitband_placed.odb
```

## Tool and platform

- OpenROAD: `/mnt/d/tools/openroad/bin/openroad`, run per stage as
  `stdbuf -oL -eL openroad -no_init -no_splash -exit -threads 8 <stage>.tcl > logs/<stage>.log 2>&1`.
- PDK: Volare sky130A `0fe599b2afb6708d281543108caf8310912f54af`.
- Platform LEF/TLEF: `OpenROAD-flow-scripts/flow/platforms/sky130hd/lef`.
- Macro LEF: `sky130_sram_2kbyte_1rw1r_32x512_8.lef`.

## Limitations

- Density fill removed; it must be regenerated after routing.
- Only the left met4 rail of each pin is tied (one via column per rail); the
  right rails are connected inside the macro, not separately strapped.
- No routing, extraction, DRC/LVS, IR-drop or signoff claim.
- Split-band timing numbers are from `estimate_parasitics -placement`, not
  extracted parasitics.
