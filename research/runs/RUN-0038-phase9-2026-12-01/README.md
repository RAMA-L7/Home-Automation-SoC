# RUN-0038 — Phase 9: Macro floorplan architecture exploration

**Date:** 2026-12-01
**Baseline:** RUN-0036-phase7-2026-12-01 (post-CTS post-repair, WNS -15.13, residual 1,057,399)
**Question:** Does a floorplan-level change (wider vertical macro channels) reduce global-route
congestion below the RUN-0036 baseline, after the Phase 8 blockage intervention failed?

## Answer (honest)

No zero-overflow route produced. Candidate A (wider vertical channels, 40 um) reduced
met2 overflow by -58 % and met4 by -40 %, but met1/met3/met5 worsened and total residual
only marginally improved (989,354 vs 1,057,399, -6.4 %). Comparison is confounded by
instance count (pre-repair 44,740 vs post-repair ~200,000) and iteration count (5 vs 10).

Highest verified physical stage: pre-repair global route, FAIL, 989,354 residual (5 iterations).
Post-CTS checkpoint remains RUN-0036 `rep2` (1,057,399 residual).

## Evidence layout
- `physical/` — config + floorplan + placement + route scripts
- `audit/` — geometry variant analysis (geom_variants.json, geom_analysis.py), congestion not re-parsed (numbers from log)
- `logs/` — stage logs
- `physical/fp1/` — generated DB/DEF (gitignored)