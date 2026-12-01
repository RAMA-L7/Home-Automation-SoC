# Phase 9 — Macro Floorplan Architecture Exploration (RUN-0038)

## Summary

Phase 8 rejected the blockage intervention. Phase 9 explored three floorplan
alternatives by geometry + routing-resource analysis first (no full runs), then
implemented one (Candidate A: wider vertical macro channels, 40 um) and ran a
global route. Result: mixed — met2 -58 %, met4 -40 %, but met1/met3/met5
worsened; total residual 989,354 vs 1,057,399 (-6.4 %). No zero-overflow route.

## Candidate comparison

See RUN-0038/RESULTS.md table. Selected: Candidate A (lowest vertical pressure,
single variable, low cost, no PDN/pin change).

## Implementation result

Pre-repair placed DB: 44,740 instances, legal, WNS -216.98 / TNS -612,072.69.
Global route (5 iter): residual 989,354 (met1 461,492; met2 262,748; met3 51,734;
met4 160,573; met5 52,807), usage 18.48 %, WL 23,096,411 um, GRT-0116.

## Honest limitations

Instance-count and iteration-count mismatch vs baselines; no repair/CTS/route
completion; no signoff. Post-CTS checkpoint remains RUN-0036 rep2.