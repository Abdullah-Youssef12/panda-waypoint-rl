# Approach 4 · Frozen SAC results

All four ordered waypoints require ten consecutive 0.05 s intervals inside 2 cm. The 400-step horizon remains provisional. The official 30-case comparison is sealed.

| Dataset | Successful routes | Rate | Wilson 95% interval |
|---|---:|---:|---:|
| Historical online | 3/120 | 2.50% | 0.85–7.09% |
| A4 online | 6/6 | 100.00% | 60.97–100.00% |
| baseSeen | 45/56 | 80.36% | 68.16–88.66% |
| baseDev | 10/12 | 83.33% | 55.20–95.30% |
| step500 | 9/12 | 75.00% | 46.77–91.11% |
| step1000 | 12/12 | 100.00% | 75.75–100.00% |
| step1500 | 12/12 | 100.00% | 75.75–100.00% |
| finalDev | 12/12 | 100.00% | 75.75–100.00% |
| finalSeen | 56/56 | 100.00% | 93.58–100.00% |
| val42033 | 50/50 | 100.00% | 92.87–100.00% |
| val43033 | 50/50 | 100.00% | 92.87–100.00% |
| val44033 | 50/50 | 100.00% | 92.87–100.00% |
| val45033 | 50/50 | 100.00% | 92.87–100.00% |
| Validation | 200/200 | 100.00% | 98.12–100.00% |

Training minus validation was +0.00 percentage points. The absolute gap was 0.00 points. Compare finalSeen against Validation. The 56 distinct historical routes were selected from the original training lineage. Online episodes use exploratory commands and evolving weights. Their intervals are descriptive only. The last incomplete episode is excluded from online success and counted in the budget.

## Validation outcomes

Completed holds by waypoint were 200, 200, 200 and 200 out of 200. There were 0 timeouts, 0 collisions and 0 joint-limit violations. Mean final error was 0.00965 m, mean simulated time was 7.14 s, and mean computer time was 1.62 s per route. Timing depends on concurrent workers.


## Interpretation

The original weights were trained at gain 1.00. Only the continuation and its reconstructed replay use gain 1.60 throughout. Two consecutive development checks reached 12/12. The 1,500-step checkpoint beat the 1,000-step checkpoint on final error. The four validation seeds were evaluated after freezing. These results apply to the local sampler, with no claim of universal success or a matched TD3 comparison.

Training consumed 1500 new steps. Total confirmed steps were 290500 with 5,000 reserved and 4500 available. The frozen rollouts consumed 57958 evaluation steps separately. Another 1,500 recorded transitions were re-executed offline for verification.

See checks.csv for parameter changes and entropy, audit.csv for the replay check, metrics.csv for errors and smoothness, all-episodes.csv for route details and curves.png for training history.
