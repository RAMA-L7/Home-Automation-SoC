# RUN-0032 — Macro Feasibility and First Real-Macro Physical Attempt

Phase 5B evidence bundle. Base commit `920d9b4`. All work is post-deadline
(original deadline 2026-11-28T12:17:36Z) and additive.

## Question

RUN-0031 attributed 3,083 design-rule report rows to 94 nets (1,760 macro pins,
1,242 standard-cell pins) and showed the 0.04 ns macro `max_transition` is
unachievable even at fanout 1. Phase 5B asked: where does that limit come from,
is it real, do the macro views we place actually match, can buffering fix it,
and does the design get through a real placement/CTS flow if it does.

## Answer in one paragraph

The 0.04 ns limit is an OpenRAM generator artifact (`slews[-1]` written as
`max_transition`), fixed upstream on 2026-10-16 in OpenRAM PR #306; the pinned
PDK predates it. A derived Liberty with 0.5 ns (`lib/…_derived.lib`) is used for
the physical run, PDK untouched. The real macro views match the netlist pin for
pin (80 instances, 11 ports, widths equal). With the real abstract the design
floorplans and places legally, but it is not feasible at 20 ns: WNS −62.27 ns
before repair, −15.57 ns after `repair_design` inserted 77,788 buffers, and
1,370 macro input pins still violate the *relaxed* 0.5 ns slew limit (worst
29.89 ns). The library limit is therefore real but not the binding constraint —
interconnect to the 80 banked macros is. CTS ran on the design; PDN, routing
and extraction did not, so there is no signoff claim.

## Contents

| path | what it is |
|---|---|
| `manifest.md` | inputs, hashes, tools, artifacts |
| `commands.md` | exact commands used |
| `audit/macro_views.js` + `.json` | LEF/Liberty/Verilog/netlist/placeholder matrix |
| `audit/def_fanout.js` + `fanout_*.json` | fanout histograms before/after buffering |
| `physical/RESULTS.md` | measured stage results with tables |
| `physical/READINESS_MATRIX.md` | stage-by-stage status and blockers |
| `physical/physical_config.tcl`, `01`–`04` | reproducible flow |
| `physical/fp1/` | DEF/ODB per stage |
| `logs/` | OpenROAD logs and metrics |
| `lib/…_derived.lib` | derived macro Liberty (0.04 → 0.5) |

## Reproduce

```bash
# inside WSL Ubuntu-24.04
cd /mnt/d/Home-Automation-SoC/research/runs/RUN-0032-macro-feasibility-2026-11-30
bash scripts/run_physical.sh
```

## What is not claimed

No CTS-closed, routed, extracted, DRC-clean or signoff result. No tapeout
readiness. No RTL or timing-exception change. No PDK modification.
