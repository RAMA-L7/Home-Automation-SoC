# RUN-0033 — Phase 5C Physical Bottleneck Recovery

Base commit `d5b4245` (Phase 5B), preserved unmodified and read-only. All work is
post-deadline (original deadline 2026-11-28T12:17:36Z) and additive.

## Question

5B ended with four open physical questions: (A) why do 1,370 macro input pins
still violate slew, worst 29.89 ns; (B) why does `detailed_placement` stall for
10–13 min on the post-CTS database; (C) is the −2.04 ns CTS skew real or a
modelling artifact; (D) how do the macro `vccd1`/`vssd1` power pins join a
platform PDN that only knows `VDD`/`VSS`/`VPWR`/`VGND`. 5C had to execute, not
audit.

## Answer in one paragraph

(A) Failure is a distance law: every `addr1` pin fails because its driver is a
median 3.4 mm away (worst 7.1 mm), and a distributed chain with ≤1.27 mm stages
clears it, while a buffer at the pin changes nothing. (B) DPL is not hanging: it
is fed 77,766 off-row and 54,723 inside-macro resizer buffers and its negotiation
legalizer never gets below ~43.5 k illegal cells; a global re-placement pass
legalizes the same DB in 63 s + 8 s, and CTS on that legal DB plus a 9.9 s DPL
produces the first **legal post-CTS database**. (C) CTS is valid but poor:
5.01–7.19 ns insertion delay, 2.10 ns skew, 17 levels, 3.2–5.6 mm average sink
wire; hold is clean. (D) The naming half is fixed (160/160 macro PG pins now on
VDD/VSS, validated against LEF `USE POWER`/`USE GROUND`), but the physical grid
still touches **0/80** macro rails; a naive met4 strap attempt shorted VDD to
VSS and is recorded as rejected. Routing remains blocked, correctly.

## Contents

| path | what it is |
|---|---|
| `physical/RESULTS.md` | measured stage tables |
| `manifest.md` | inputs, hashes, tools, artifacts, what is local-only |
| `commands.md` | exact commands |
| `audit/macro_locality.csv` | 4,720 macro input pins: driver, dx/dy, distance |
| `audit/slew_vs_distance.json` | distance buckets, per-class stats, r = 0.725, top 20 |
| `audit/local_repeaters.csv` | 1,370 load-end repeaters and their placement |
| `audit/chain_results.json` | slews before/after K = 4/8/16/32 distributed stages |
| `audit/row_capacity_*.json` | off-row / inside-macro cell counts per DEF |
| `audit/def_placement_repaired.json` | coordinate-stacking check (max stack 2) |
| `audit/pdn_overlap_platform.json` | 0/80 macros touched by the platform grid |
| `audit/pdn_overlap_rails.json` | rejected rail-strap run, still 0/80 |
| `audit/violating_macro_pins.txt` | the 1,370 pin list extracted from the 5B log |
| `physical/01`–`08` | analysis, experiments, DPL diagnosis, CTS, PDN |
| `logs/` | OpenROAD logs incl. RSS samples and the DPL iteration table |
| `scripts/` | drivers with timeouts and RSS sampling |

## Reproduce

```bash
# inside WSL Ubuntu-24.04
cd /mnt/d/Home-Automation-SoC/research/runs/RUN-0033-physical-bottleneck-2026-11-30

PHYS_TAG=loc1  openroad ... physical/01_macro_locality.tcl
PHYS_TAG=loc2  openroad ... physical/02_local_repeaters.tcl
PHYS_TAG=chain1 openroad ... physical/03_repeater_chain.tcl
bash scripts/run_dpl_diag.sh repaired <5B repaired.odb>      # stalls, by design
bash scripts/run_replace.sh gp1                              # GP + DPL -> legal
PHYS_TAG=cts1  openroad ... physical/05_cts_analyze.tcl
PHYS_TAG=pdn0 PDN_MODE=platform openroad ... physical/06_pdn.tcl
PHYS_TAG=pdn1 PDN_MODE=rails    openroad ... physical/06_pdn.tcl
PHYS_TAG=leg1  openroad ... physical/07_cts_on_legal.tcl     # legal CTS DB
PHYS_TAG=sta1  openroad ... physical/08_sta_legal_cts.tcl
node audit/locality_join.js && node audit/chain_results.js
node audit/pdn_macro_overlap.js physical/pdn0/pdn.def --json audit/pdn_overlap_platform.json
```

## What is not claimed

No routed, extracted, PDN-complete, IR-checked, DRC/LVS-clean or signoff
result. The legal CTS database has WNS −25.02 ns: legal, not good. No RTL change,
no new timing exception, no PDK or macro-electrical change, no modification of
`RUN-0032` or of the baseline commit.
