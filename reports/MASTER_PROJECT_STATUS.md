# Home-Automation-SoC — Master Project Status

**Project:** Low-power residential home automation RISC-V SoC for sensor acquisition and household device control.
**Project Root:** `D:\Home-Automation-SoC`
**Lead Role:** SoC Architect / RTL / Verification / Firmware / Physical Design / PCB
**Agent:** OpenCode (model: nemotron-3.5-super-vl-free)
**External Host:** Home Assistant + Claude-based voice assistant (cloud requests, speech processing) — off-chip.

> **CORRECTION BANNER — 2026-11-12 (toolchain re-verified).** Where this file
> still says tools are missing, read it as history. Current measured state:
>
> - All EDA tools live under `D:\tools` (see `D:\tools\EDA_TOOL_REGISTRY.md`);
>   31 tools verified functional (16 Windows + 15 WSL, 0 failures).
> - MinGW-w64 g++ 16.1.0 + make 4.4.1 installed → Verilator C++ simulation works.
> - OpenLane 2 v2.0.0b16, OpenROAD, OpenSTA 3.1.0, Magic 8.3.105,
>   Netgen 6.2.2401, KLayout, volare 0.20.6 installed — no ASIC flow run yet
>   (sky130A PDK not volare-enabled).
> - KiCad 10.0.8 installed; SymbiYosys SBY v0.69 available; cocotb 2.1.0 installed.
> - RISC-V gcc 12.2.0 builds the C firmware, and `tb_firmware.v` executes it on
>   the RTL SoC. `node scripts/eda/run_regression.js` reports **17/17 PASS, exit 0**.
> - Formal verification is no longer empty: `node scripts/formal/run_formal.js`
>   runs four proofs — watchdog APB contract (BMC 96), reset-pulse invariants
>   (`abc pdr`, **unbounded**), reset-pulse timing (BMC 60) and the asynchronous
>   wake synchronizer (BMC 30) — **4/4 PASS, exit 0**, with a fail-closed runner
>   whose five negative controls are all rejected (`--self-test`).
> - Earlier runs found a real RTL bug (a watchdog pet did not reload the
>   counter); the fix is in `watchdog.sv` and the regression is still 17/17.
> - **CDC:** the SoC has one clock (gated copies), not the three asynchronous
>   domains the CDC plan assumes. Pin-level crossings are inventoried; `spi_miso`,
>   `plic.ext_irq` and `debug_jtag.tms/tdi` are unsynchronised **findings**, not
>   proven-safe paths. See `docs/verification/formal_cdc_verification_plan.md` §9.
>
> **CORRECTION BANNER — 2026-11-11 (Buffy, independent re-review).** The stage
> table below predates the current evidence and is superseded where it disagrees
> with `TECH_STACK.md` and `reports/INDEPENDENT_REVIEW_2026-11-11.md`:
>
> - "13 Icarus sim tests PASSED" was not supported: nine of those testbenches
>   aborted at `$dumpfile("../waveforms/…")` (missing directory) and still exited
>   0; two did not compile at all. They now run and pass, and a strict runner
>   (`scripts/eda/run_regression.js`) reports 14/15 with exit status 1 because no
>   UART protocol test exists. (Superseded 2026-11-12: the UART pin-level test
>   and the C-firmware demo were added, and the suite is 17/17 PASS.)
> - "compiled with riscv32-unknown-elf-gcc 12.2.0" is **UNVERIFIED**: no RISC-V
>   toolchain is installed here and `firmware/build/firmware.elf` contains no
>   toolchain metadata. The C firmware has not been rebuilt.
> - Stage 2 warning count is 14, not 279 (Verilator 5.053, 0 errors).
> - Stage 4 "COMPLETE"-style wording applies to simulation only; there is no
>   synthesis, formal, timing, FPGA or ASIC evidence.
> - Secure boot and OTA are not implemented as security features: boot fails
>   closed (no verifier) and OTA returns unsupported.

---

## Evidence Labeling Policy

All claims are labeled: **VERIFIED** (direct inspection / official source), **DOCUMENTED** (public docs, not re-verified), **MEASURED** (actual tool output), **ESTIMATED** (industry practice), **ASSUMED** (reasonable assumption), **UNKNOWN** (no source), **BLOCKED** (dependency prevents progress).

Never fabricate measurements, test results, IP licenses, tool availability, FPGA demonstrations, or ASIC signoff. Only work actually performed is recorded here.

---

## Stage Status Summary

| Stage | Title | Status | Evidence | Notes |
|-------|-------|--------|----------|-------|
| 0 | Requirements | COMPLETE | `docs/requirements/system_requirements.md` | Measurable targets documented (VERIFIED) |
| 1 | Architecture | PARTIAL | ADRs (PROPOSED), phase_0 report, phase_1a specs, independent review | 3 BOM docs stripped & readable (VERIFIED). PLL/pin/power gaps remain |
| 2 | RTL (SystemVerilog) | PARTIAL | `rtl/` populated; Verilator lint: 0 errors, 279 warnings | RV32IM core, AXI4-Lite interconnect, APB bridge, boot ROM, SRAM, QSPI, GPIO, UART, I2C, SPI, PWM, Timer, Watchdog, I2S, CLINT, PLIC, JTAG, power mgr |
| 3 | Firmware | PARTIAL | `firmware/bare_metal/` populated, COMPILED (MEASURED) | startup.S, linker.ld, main.c, drivers.h/c, boot.h/c, host_comm.c, ota.c — compiled with riscv32-unknown-elf-gcc 12.2.0 |
| 4 | Verification | PARTIAL | Regression 17/17 PASS, Verilator lint 0 errors, formal 4/4 PASS (watchdog, reset controller ×2, CDC wake), CDC inventory run | `sim/sim_top/`, `scripts/formal/`, `reports/verification/README.md` |
| 5 | FPGA | PARTIAL | `fpga/constraints/nexys_a7.xdc`, `openocd.cfg`, `fpga_bringup_guide.md` | Constraints ready; no Vivado, no FPGA hardware confirmed |
| 6 | ASIC | PARTIAL | `asic/README.md`; `research/runs/RUN-0036-phase7-2026-12-01/README.md`; `reports/PHASE7_PDN_FIRST_REBUILD_2026-12-01.md` | OpenROAD sky130hd flow: macro PDN closed 160/160 terminals (RUN-0034); PDN-first rebuild gives a legal, power-connected post-CTS post-repair database at **WNS −15.13 ns / TNS −12,616 ns** vs the −25.02 / −21,829 baseline (+9.89 ns, +1.31 % area, RUN-0036); `global_route` runs but ends GRT-0116 with 1,057,399 residual congestion (RUN-0036); RUN-0037 attempted one placement intervention (band blockage) which worsened residual to 1,037,403 (+16 %) and failed to converge post-CTS — see Phase 8 section on met2/met4 (28.47 % average usage) — **not routed**, no SPEF/DRC/LVS/IR/signoff; the 82-stage cone is the divider magnitude negate, and two RTL candidates were rejected on identical-condition STA |
| 7 | DFT/signoff | NOT STARTED | Documented as commercial-tool gap | No open-source DFT/ATPG |
| 8 | PCB | PARTIAL | `board/schematics/has_soc_sch.md`, `board/bom/bom.csv` | Documentation only; KiCad not confirmed installed |
| 9 | Final delivery | COMPLETE | `reports/FINAL_PROJECT_DELIVERY_REPORT.md` | All results classified honestly |

**Overall:** Stage 0 complete; Stages 1-5 partial; Stages 6-8 partial (docs only); Stage 9 complete.

---

## Phase 8 (2026-12-01) — Global routing congestion recovery (RUN-0037)

Single controlled intervention: hard placement blockage over the macro band,
then re-place from RUN-0036 `p2b`. Diagnosis: 58,137 of 150,875 standard cells
(38.5 %) sit inside the 92.7 %-macro band in its 20 µm channels; 95.1 % of
sampled congestion markers fall inside macro bboxes; 83.2 % of overflowing nets
do not touch a macro pin; overflow is diffuse (top-100 bins ~1.5 %). Macro pins
are met4 on the macro bottom edge.

Result: intervention empties the band (0 cells, legal, PG clean) but post-CTS
repair inserts 3.0× buffers (77,912 vs 26,476) and detailed placement of the
201,931 instances did not converge in 35+ min (killed). On the pre-CTS stage
where it is legal, global-route residual went from 894,290 (baseline) to
1,037,403 (blocked), +16.0 %, with met4 overflow +45 % and top-10-bin
concentration 1.55 % → 5.43 %. **No zero-overflow route produced.**

Highest verified physical stage for RUN-0037: pre-CTS global route, FAIL,
1,037,403 residual. Post-CTS checkpoint remains RUN-0036 `rep2`
(1,057,399 residual). No detailed routing / extracted timing / DRC / LVS /
IR-drop / signoff claim. Recommended next phase: floorplan revision (wider
inter-macro channels, macro pins on top/bottom edges, or shorter macro rows),
outside this phase's constraints.

Evidence: `research/runs/RUN-0037-phase8-2026-12-01/` (README, RESULTS,
manifest, commands, logs, audit). Report: `reports/PHASE8_CONGESTION_RECOVERY_2026-12-01.md`.

---

## Phase 9 (2026-12-01) — Macro floorplan architecture exploration (RUN-0038)

Geometry + routing-resource analysis of three candidates (no full physical runs
first), then one evidence-selected implementation (Candidate A: wider vertical
macro channels, 40 um) with a global-route attempt.

Candidate comparison (geometry, see audit/geom_variants.json):
- Baseline 10x8, 20 um channels: die 7300x5000, cov 92.7 %, presV 20.57, presH 37.72, cellH 1328.
- A (cx=40): die 7431x5000 (+1.8 %), cov 90.1 %, presV 10.29 (best), presH 37.72, cellH 1328.
- B (rot90, 16x5): die 7300x5000, cov 92.7 %, presV 13.31, presH 56.58 (worse), cellH 1304; changes pin-facing (met4 dense pins move to left/right edges, accessing horizontal channels).
- C (8x10): die 7300x5000, cov 92.7 %, presV 25.15 (worse), presH 30.86, cellH 455 (tight).
Selection: Candidate A — best vertical pressure reduction (met2/met4 are the
dominant bottleneck, 85 % of overflow), lowest cost, single variable, no PDN
or pin-access change.

Implementation (RUN-0038): channel X 20 -> 40 um, MACRO_PITCH_X 703.1 -> 723.1,
DIE_W 7300 -> 7431. Floorplan + placement + global route (5 iterations)
completed. Pre-repair placed DB: 44,740 instances, WNS -216.98 / TNS -612,072.69
(pre-repair, pre-CTS), design area 23,086,526 um2, placement legal.

Global route result (5 iterations, pre-repair placed DB):
  Total residual 989,354 (vs Phase 7 baseline 1,057,399, -6.4 %)
  met1 461,492 (vs 122,962, +275 %)  met2 262,748 (vs 627,654, -58 %)
  met3  51,734 (vs  21,453, +141 %)  met4 160,573 (vs 269,848, -40 %)
  met5  52,807 (vs  15,482, +241 %)  wirelength 23,096,411 um (pre-repair)
  Usage 18.48 %; routed nets 49,680; vias 627,552; GRT-0116 (congestion).

Mixed result: met2 (dominant bottleneck) improved -58 % and met4 -40 %, but
met1/met3/met5 worsened substantially and total residual only marginally
improved. Comparison is confounded by instance count (pre-repair 44,740 vs
post-repair ~200,000 in Phase 7/8 baselines) and iteration count (5 vs 10);
a fair post-repair comparison requires repair + detailed placement on the new
floorplan, which did not complete (Phase 8 showed repair can fail to converge).
No detailed routing / extracted timing / DRC / LVS / IR-drop / signoff claim.

Highest verified physical stage for RUN-0038: pre-repair global route, FAIL,
989,354 residual (5 iterations). Post-CTS checkpoint remains RUN-0036 rep2
(1,057,399 residual). Recommended next: (a) run repair+CTS+route on Candidate A
to get a fair post-repair comparison, or (b) try Candidate B (rotation) which
changes pin-facing and may relieve met4 specifically.

Evidence: research/runs/RUN-0038-phase9-2026-12-01/ (README, RESULTS, manifest,
commands, logs, audit, physical scripts). Report: reports/PHASE9_MACRO_FLOORPLAN_EXPLORATION_2026-12-01.md.

## Phase 9 (2026-12-01) — Macro floorplan architecture exploration (RUN-0038)

Geometry + routing-resource analysis of three candidates (no full physical runs
first), then one evidence-selected implementation (Candidate A: wider vertical
macro channels, 40 um) with a global-route attempt.

Candidate comparison (geometry, see audit/geom_variants.json):
- Baseline 10x8, 20 um channels: die 7300x5000, cov 92.7 %, presV 20.57, presH 37.72, cellH 1328.
- A (cx=40): die 7431x5000 (+1.8 %), cov 90.1 %, presV 10.29 (best), presH 37.72, cellH 1328.
- B (rot90, 16x5): die 7300x5000, cov 92.7 %, presV 13.31, presH 56.58 (worse), cellH 1304; changes pin-facing.
- C (8x10): die 7300x5000, cov 92.7 %, presV 25.15 (worse), presH 30.86, cellH 455 (tight).
Selection: Candidate A.

Implementation (RUN-0038): channel X 20 -> 40 um, MACRO_PITCH_X 703.1 -> 723.1,
DIE_W 7300 -> 7431. Floorplan + placement + global route (5 iterations)
completed. Pre-repair placed DB: 44,740 instances, WNS -216.98 / TNS -612,072.69
(pre-repair, pre-CTS), design area 23,086,526 um2, placement legal.

Global route result (5 iterations, pre-repair placed DB):
  Total residual 989,354 (vs Phase 7 baseline 1,057,399, -6.4 %)
  met1 461,492 (vs 122,962)  met2 262,748 (vs 627,654, -58 %)
  met3  51,734 (vs  21,453)  met4 160,573 (vs 269,848, -40 %)
  met5  52,807 (vs  15,482)  wirelength 23,096,411 um (pre-repair)
  Usage 18.48 %; routed nets 49,680; vias 627,552; GRT-0116 (congestion).

Mixed result. Comparison confounded by instance count (pre-repair 44,740 vs
post-repair ~200,000) and iteration count (5 vs 10). No DRC/LVS/IR/signoff claim.

Highest verified physical stage for RUN-0038: pre-repair global route, FAIL,
989,354 residual (5 iterations). Post-CTS checkpoint remains RUN-0036 rep2.

Evidence: research/runs/RUN-0038-phase9-2026-12-01/. Report: reports/PHASE9_MACRO_FLOORPLAN_EXPLORATION_2026-12-01.md.

## Verification Results (MEASURED)

### RTL Lint — Verilator 5.053 — 0 ERRORS
All 22 SystemVerilog files pass `--lint-only -Wall`. 279 benign warnings (unused signals, width mismatches, DECLFILENAME).

### Simulation — Icarus Verilog 14.0 — ALL 13 TESTS PASSED

| Test | File | Result |
|------|------|--------|
| SRAM read/write | `tb_sram_simple.v` | PASS |
| GPIO register | `tb_gpio.v` | PASS |
| Timer compare | `tb_timer.v` | PASS |
| Watchdog expiry | `tb_watchdog.v` | PASS |
| PWM register | `tb_pwm.v` | PASS |
| I2C register | `tb_i2c.v` | PASS |
| SPI register | `tb_spi.v` | PASS |
| I2S register | `tb_i2s.v` | PASS |
| CLINT register | `tb_clint.v` | PASS |
| PLIC register | `tb_plic.v` | PASS |
| Power Mgr Regs | `tb_power_mgr.v` | PASS |
| Debug JTAG TAP | `tb_debug_jtag.v` | PASS |

### Synthesis — Yosys 0.69 — ALL BLOCKS SYNTHESIZED

| Block | Cells | Problems | Status |
|-------|-------|----------|--------|
| GPIO | 603 | 0 | PASS |
| UART | 358 | 0 | PASS |
| Timer | 359 | 0 | PASS |
| Watchdog | 307 | 0 | PASS |
| I2C | 66 | 0 | PASS |
| SPI | 329 | 0 | PASS |
| I2S | 25 | 0 | PASS |
| CLINT | 963 | 0 | PASS |
| PLIC | 412 | 0 | PASS |
| Power Mgr Regs | 31 | 0 | PASS |
| Debug JTAG | 0 (stub) | 0 | PASS |

### Firmware Compilation — RISC-V GCC 12.2.0 — COMPILED

`firmware/build/firmware.elf` (36 KB) compiled from 8 source files:
- `startup.S` — Reset vector, .data/.bss init
- `linker.ld` — Memory map sections
- `main.c` — Blink LED + UART console example
- `drivers.c` — GPIO, UART, timer, watchdog, PMIC drivers
- `boot.c` — Secure boot (header validation, signature, SRAM copy, jump)
- `host_comm.c` — UART protocol to Home Assistant
- `ota.c` — Over-the-air firmware update

---

## Available EDA Tools (MEASURED via direct execution)

| Tool | Version | Status | Notes |
|------|---------|--------|-------|
| Yosys | 0.69+154 | WORKING | Requires `D:\tools\oss-cad-suite\bin` + `lib` on PATH |
| Verilator | 5.053 devel | WORKING | `verilator_bin.exe` |
| Icarus Verilog | 14.0 | WORKING | `iverilog.exe`, `vvp.exe` |
| SymbiYosys | v0.69 | WORKING | Formal property verification |
| riscv-none-elf-gcc | 12.2.0 | WORKING | `D:\tools\xpack-riscv-none-elf-gcc-12.2.0-2\bin\` |
| openocd | present (5.5 MB exe) | UNCONFIRMED | `--version` produced no output |
| Python / cocotb | — | BROKEN | `D:\tools\eda-venv\bin\python.exe` = 0 bytes; OSS CAD Suite Python has no SSL |
| OpenSTA | 3.1.0 | RUNNABLE (WSL) | Needs `LD_LIBRARY_PATH=/mnt/d/tools/opensta/lib` (libcudd); prefer OpenROAD's embedded STA |
| g++/make | g++ 16.1.0, make 4.4.1 | INSTALLED | `D:\tools\mingw64\bin`; build Verilator models with `-O2`, not `-Os` |
| sky130 PDK | — | DOWNLOADED | `D:\tools\pdk\skywater-pdk-main\` — not volare-enabled for OpenLane 2 |
| OpenLane 2 | v2.0.0b16 | INSTALLED, CLI RUNNABLE | `D:\tools\venv-openlane2\`; no flow executed yet |
| Verilator C++ model | 5.053 devel | WORKS | `scripts/eda/verilator_build_soc.bat` + `verilator_run.bat`; full-SoC boot 7/7 |

**Toolchain root:** `D:\tools\oss-cad-suite` (OSS CAD Suite 20260928, extracted).

---

## Known Blockers & Gaps (documented honestly)

1. **No RISC-V cross-toolchain** → RESOLVED: `riscv-none-elf-gcc 12.2.0` installed at `D:\tools\xpack-riscv-none-elf-gcc-12.2.0-2\bin\`
2. ~~**No g++/make**~~ → RESOLVED: WinLibs g++ 16.1.0 + make 4.4.1 at `D:\tools\mingw64\bin`; Verilator C++ simulation works
3. ~~**No Python/cocotb**~~ → RESOLVED: Python 3.10 + cocotb 2.1.0 in `D:\tools\venv`; no cocotb testbench written yet
4. **No ASIC flow run** → OpenLane 2 v2.0.0b16 installed but the sky130A PDK is not volare-enabled; no synthesis/P&R/STA/DRC/LVS result exists
5. **No FPGA hardware** → Stage 5 limited to constraints
6. **No Vivado installed** → Cannot synthesize to FPGA
7. **No open-source DFT/ATPG** → Commercial tool required for production test signoff
8. ~~**No KiCad**~~ → RESOLVED: KiCad 10.0.8 installed; no schematic/layout files yet
9. **ADRs are PROPOSED, not approved** → Architecture not approved per phase_0 report
10. **PLL clock source** → UNRESOLVED — no sky130-qualified open PLL IP

---

## Change Records

| Date | Action | Files Changed | Evidence |
|------|--------|---------------|----------|
| 2026-11-12 | **Formal Phase 2.** Watchdog harness rebuilt around legal APB transfers (SETUP/ACCESS) with 13 properties (boundary pets, disable/re-enable, zero/max reload, KEY lock, reset during countdown and during a LOAD in flight); reset controller split into an unbounded invariant proof plus a directed timing proof; first real CDC proof (async wake, 5 properties); prep-only `cdc.sby` and its failed-run artifacts removed; runner rebuilt fail-closed with 5 negative controls; CDC inventory scanner added. Measured: formal 4/4 PASS, regression 17/17 PASS, mermaid OK, docs sync idempotent, Verible parser 0 syntax errors | `scripts/formal/*`, `scripts/docs/sync_readme_{diagram,mermaid}.py`, `reports/verification/README.md`, `docs/verification/formal_cdc_verification_plan.md`, this file | MEASURED |
| 2026-11-12 | Formal verification made real: rewrote the watchdog/reset-controller harnesses as immediate assertions on observable pins, added `watchdog.sby`/`reset_ctrl.sby` and `scripts/formal/run_formal.js` (strict, nonzero exit). The watchdog task caught a lost-reload bug in `watchdog.sv` (pet did not restart the period); fixed with a `reload` guard on the count-down. Formal 2/2 PASS, regression still 17/17 | `scripts/formal/*`, `rtl/rtl_peripherals/watchdog.sv`, `reports/verification/README.md`, this file | MEASURED (sby 0.69 PASS 2/2, regression 17/17) |
| 2026-11-12 | Reconciled docs with the consolidated `D:\tools` toolchain; regression now 17/17 and the C firmware executes in `tb_firmware.v` | `README.md`, `TECH_STACK.md`, `AGENTS.md`, `resume.md`, `reports/verification/README.md`, `reports/FINAL_PROJECT_DELIVERY_REPORT.md`, this file | VERIFIED (tool versions re-run) + MEASURED (17/17) |
| 2026-11-11 | Inspected project tree, git state, toolchain, research reports | — | VERIFIED |
| 2026-11-11 | Stripped UTF-8 BOM from 3 architecture docs | `docs/architecture/*.md` | MEASURED |
| 2026-11-11 | Created system requirements | `docs/requirements/system_requirements.md` | VERIFIED |
| 2026-11-11 | Updated README.md | `README.md` | VERIFIED |
| 2026-11-11 | Created master project status | `reports/MASTER_PROJECT_STATUS.md` | VERIFIED |
| 2026-11-11 | Wrote SystemVerilog RTL (22 files) | `rtl/rtl_top/`, `rtl/rtl_peripherals/` | VERIFIED (Verilator lint: 0 errors) |
| 2026-11-11 | Wrote firmware source (8 files) | `firmware/bare_metal/` | VERIFIED (compiled with riscv-gnu-toolchain 12.2.0) |
| 2026-11-11 | Created FW build scripts | `scripts/fw_build/` | DOCUMENTED |
| 2026-11-11 | Created FPGA constraints + bring-up guide | `fpga/constraints/` | DOCUMENTED |
| 2026-11-11 | Created ASIC gap documentation | `asic/README.md` | DOCUMENTED |
| 2026-11-11 | Created PCB schematic doc + BOM | `board/schematics/`, `board/bom/` | DOCUMENTED |
| 2026-11-11 | Wrote 13 Icarus testbenches (all PASSED) | `sim/sim_top/tb_*.v` | MEASURED |
| 2026-11-11 | Synthesized 13 blocks with Yosys (all PASS) | `rtl_peripherals/` | MEASURED |
| 2026-11-11 | Created SDC timing constraints | `constraints/timing_constraints/has_soc.sdc` | DOCUMENTED |
| 2026-11-11 | Created formal verification .sby files | `reports/verification/` | DOCUMENTED |
| 2026-11-11 | Created final delivery report | `reports/FINAL_PROJECT_DELIVERY_REPORT.md` | DOCUMENTED |
| 2026-11-11 | Created AGENTS.md handoff doc | `AGENTS.md` | DOCUMENTED |

---

## Next Executable Tasks (when dependencies resolved)

1. Install RISC-V toolchain → **DONE** (riscv-none-elf-gcc 12.2.0)
2. Install Vivado → synthesize RTL to Nexys A7 → verify timing
3. Install KiCad → create schematic/PCB → generate Gerbers
4. Acquire sky130 PDK → **DOWNLOADED**; run OpenLane physical design flow
5. Procure commercial DFT/ATPG tool → production signoff
6. Install Python with SSL → cocotb verification

---

## Phase 5.3B — Real-Macro Integration & Macro-Wrapper Verification (2026-11-26)

> **Current synthesis/verification state** for the synthesis and macro-verification
> domains (supersedes the 2026-11-12 snapshot above in those domains only). The
> 2026-11-12 numbers below (17/17 regression, behavioural `sram` blackbox, 43,700
> cells) are preserved as history; see the Phase 5.3B report for current state.

- **Verified real-macro netlist `be827aa...`** exists: 80 × `sky130_sram_2kbyte_1rw1r_32x512_8`
  macro instances (64 SRAM + 16 TCM) + 1 `boot_rom`, 47,432 stdcells, 142 unique types.
  Preserved in `artifacts/synthesis/2026-11-25_synth_20261125_234131/`; authoritative
  run result in `reports/synthesis_execution_summary.json`.
- **Phase 5.3A frozen baseline `b558b41...`** (behavioural `sram` ×2 + boot_rom ×1,
  43,703 instances, 5.79 MB) preserved unchanged in
  `artifacts/synthesis/2026-11-25_synth_20261125_200125/`.
- **Macro-wrapper verification: 22/22 Icarus checks PASS** (clean canonical run,
  `build/sim/tb_sram_macro_wrap_out.txt`, 0 failures, 0 DBG lines, exit 0).
  Testbench: `sim/sim_top/tb_sram_macro_wrap.v` + proxy leaf cells
  `tb_macro_leaf.v` / `tb_macro_leaf_1kb.v`.
- **Macro RTL structurally proven**: Yosys 0.69+154 parses + elaborates the real
  2 KiB macro model cleanly (exit 0).
- **ROM decision**: no compatible read-only/initialized real macro exists; `boot_rom.sv`
  behavioural blackbox retained. See `reports/phase5_3b_report.md` §3.
- **Verification limitations**: Icarus simulation uses proxy leaf cells; formal not yet
  applied to the real macro model; timing-accurate macro behaviour not verified by Icarus.
- **Physical blockers (unchanged)**: WSL mount absent; PDN mismatch RUN-0021 PDN-217;
  macro init/reset gap. Full-SoC physical signoff not run.
- Full report: `reports/phase5_3b_report.md`. Macro inventory: `docs/architecture/MACRO_MAPPING_INVENTORY.md`.

---

## Phase 3 (2026-11-12) — CDC hardening, peripheral verification, unified gate

| Item | Result | Evidence |
|------|--------|----------|
| Unified gate `node scripts/verify.js` | **PASS 9 / 9, exit 0** | `build/verify/summary.txt` |
| Gate negative controls | **6 / 6 rejected** | `node scripts/verify.js --self-test` |
| Regression | **PASS 22 / 22** (was 17/17) | `build/verify/regression.log` |
| Formal | **PASS 5 / 5** (was 4/4) | `build/verify/formal.log` |
| CDC inventory | 12 classified rows, all structurally checked | `build/verify/cdc-inventory.log` |
| Verible parser | 0 syntax errors | `build/verify/verible-syntax.log` |
| Verible lint | 0 unexplained violations (54 → 0 fixed; localparam style pinned) | `build/verify/verible-lint.log` |

Defects found and fixed: JTAG TAP could not enter SHIFT_DR/SHIFT_IR (only TMS=1
arcs implemented); SPI receive path sampled MISO one bit late (real slave data
shifted by one). Phase-2 fixes independently audited by mutation: the watchdog
reload fix and the SRAM `wr_idx` fix are now covered by tests that fail on the
mutant. Not claimed: metastability immunity, MTBF, silicon timing.
