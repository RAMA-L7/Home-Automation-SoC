# RUN-0038 — Results

## Candidate comparison (geometry + routing-resource analysis)

| Variant | die (um) | cov % | channel X/Y (um) | tracks V/H per ch | presV | presH | cellH (um) | fits 7300x5000 |
|---|---|---|---|---|---|---|---|---|
| BASE 10x8 c20 | 7300x5000 | 92.7 | 20/20 | 43.5/29.0 | 20.57 | 37.72 | 1328 | Y |
| A cx30 10x8 | 7331x5000 | 91.4 | 30/20 | 65.2/29.0 | 13.72 | 37.72 | 1328 | N (width) |
| A cx40 10x8 | 7431x5000 | 90.1 | 40/20 | 87.0/29.0 | 10.29 | 37.72 | 1328 | N (width) |
| A cx40 cy40 | 7431x5000 | 86.2 | 40/40 | 87.0/58.0 | 10.29 | 18.86 | 1188 | N |
| B rot90 16x5 | 7300x5000 | 92.7 | 20/20 | 43.5/29.0 | 13.31 | 56.58 | 1304 | Y |
| B rot90 10x8 | 7300x5825 | 92.7 | 20/20 | 43.5/29.0 | 20.57 | 37.72 | 20 | N |
| C 8x10 | 7300x5000 | 92.7 | 20/20 | 43.5/29.0 | 25.15 | 30.86 | 455 | Y |
| C 8x10 cx40 | 7300x5000 | 90.1 | 40/20 | 87.0/29.0 | 12.57 | 30.86 | 455 | Y |

Selection: Candidate A (cx=40). Rationale: lowest vertical pressure (met2/met4 are the
dominant bottleneck, 85 % of overflow), single variable, no PDN/pin-access change, no
timing change beyond modest wirelength. Die resized to 7431x5000 (+1.8 % area).

## Implementation

- Floorplan: MACRO_PITCH_X 703.1 -> 723.1, DIE_W 7300 -> 7431, channel X 20 -> 40 um.
- Placement: global + detailed, legal, 44,740 instances.
  - Design area 23,086,526 um2 (63 % utilization).
  - Pre-repair WNS -216.98 / TNS -612,072.69 (pre-CTS, placement parasitics).
- Global route (5 iterations, pre-repair placed DB): residual 989,354, GRT-0116.

## Before / after (per-layer residual overflow)

| Layer | Phase 7 baseline (post-repair, 10 iter) | RUN-0038 (pre-repair, 5 iter) | delta |
|---|---|---|---|
| met1 | 122,962 | 461,492 | +275 % |
| met2 | 627,654 | 262,748 | -58 % |
| met3 | 21,453 | 51,734 | +141 % |
| met4 | 269,848 | 160,573 | -40 % |
| met5 | 15,482 | 52,807 | +241 % |
| Total | 1,057,399 | 989,354 | -6.4 % |

Usage: 18.48 %. Routed nets 49,680. Vias 627,552. Wirelength 23,096,411 um (pre-repair).

## Caveats (honest)

1. Instance count differs: RUN-0038 route is on the pre-repair placed DB (44,740 instances);
   Phase 7/8 baselines route on post-repair DBs (~200,000 instances). Fewer instances
   means less routing demand, so the residual comparison is not apples-to-apples.
2. Iteration count differs: 5 vs 10. More iterations reduce residual.
3. met1/met3/met5 worsened substantially; the intervention is not a clean win.
4. No repair, CTS, detailed routing, extracted timing, DRC, LVS, IR-drop or signoff.

## Conclusion

Candidate A's wider vertical channels improved the dominant met2/met4 congestion
substantially, consistent with the geometry prediction, but the total residual
improvement is marginal and horizontal layers worsened. A fair post-repair
comparison is needed before deciding. Candidate B (macro rotation, changing
pin-facing) remains the next untried alternative.