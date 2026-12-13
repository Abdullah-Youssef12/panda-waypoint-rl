# Approach 4 | Independent validation on 1,000 fresh routes

**1000/1,000 complete routes (100.00%)**. The 95% Wilson interval is 99.617% to 100.000%. The frozen agent completed 4,000/4,000 ordered holds. Collisions 0, joint-limit violations 0, timeouts 0.

**Keep Approach 4 selected.** The prespecified decision requires at least 990 complete routes and zero safety violations. It uses the observed rate. Confidence limits describe uncertainty.

The training-set score was 56/56 with the same frozen policy. Training minus validation was +0.00 percentage points (absolute gap 0.00). The earlier 200/200 is separate. This is a nominal simulation holdout drawn from the existing route sampler. It does not test unseen workspaces, noise or hardware.

## Where the agent succeeded

| Target | Active | Entered | Held / 1,000 | Completion | Hold breaks |
| --- | --- | --- | --- | --- | --- |
| 1 | 1000 | 1000 | 1000 | 100.0% | 0 |
| 2 | 1000 | 1000 | 1000 | 100.0% | 0 |
| 3 | 1000 | 1000 | 1000 | 100.0% | 0 |
| 4 | 1000 | 1000 | 1000 | 100.0% | 0 |

A hold needs ten consecutive 0.05 s intervals with both endpoints inside 2 cm. The independent trace audit checked all intervals, the true clock, scaled offsets, physical commands, rewards and terminal flags. A temporary break may be followed by a successful hold.

## Time, precision and motion

| Per-route measure | Mean | Min | Median | 95th pct | Max |
| --- | --- | --- | --- | --- | --- |
| Completion time (simulated s) | 7.1737 | 4.8 | 7.1 | 8.8 | 10.65 |
| Computer time on successes (s) | 1.5903 | 1.0313 | 1.5563 | 1.995 | 6.1575 |
| Final error on successes (cm) | 0.99235 | 0.42458 | 1.0254 | 1.2857 | 1.5681 |
| Final error, all routes (cm) | 0.99235 | 0.42458 | 1.0254 | 1.2857 | 1.5681 |
| Mean absolute increment (rad) | 0.0022121 | 0.001605 | 0.0021957 | 0.0025533 | 0.0029799 |
| Peak increment (rad) | 0.0083909 | 0.0060266 | 0.0084107 | 0.0093394 | 0.0096441 |
| Squared changes (rad²) | 0.00064984 | 0.00032277 | 0.000643 | 0.00087779 | 0.0011367 |
| Squared changes per step (rad²) | 4.5864e-06 | 2.1415e-06 | 4.5024e-06 | 6.3128e-06 | 9.2035e-06 |
| Sum of absolute joint travel (rad) | 2.2167 | 1.4199 | 2.2141 | 2.7632 | 3.4072 |
| TCP travel (m) | 0.47951 | 0.30945 | 0.47755 | 0.58173 | 0.65908 |
| Centerline / TCP travel on successes | 0.94693 | 0.79785 | 0.94694 | 1.0095 | 1.0658 |

Squared changes sum the squared differences of consecutive applied increments across seven joints, starting from zero. Lower values indicate smoother commands for comparable travel. Centerline distance connects the starting TCP and four target centers. Tolerance permits corner cutting and ratios above one. Computer time excludes sampling and is sensitive to concurrent workers.

## Robustness within the sampler

| Axis | Configured bounds (m) | Starting TCP range (m) | Target range (m) |
| --- | --- | --- | --- |
| X | 0.30 to 0.65 | 0.3000 to 0.3518 | 0.3000 to 0.4496 |
| Y | -0.30 to 0.30 | -0.0879 to 0.0821 | -0.2685 to 0.2838 |
| Z | 0.15 to 0.60 | 0.4069 to 0.5786 | 0.2796 to 0.5999 |

The sampler concentrated the targets in part of the configured box. In particular, none had X greater than 0.45 m. The validation cannot support claims for the whole box. Extending the workspace distribution would require a separate robustness study.

| Group | N | Complete | Success | Mean final cm |
| --- | --- | --- | --- | --- |
| DirectMThird High | 333 | 333 | 100.0% | 1.049 |
| DirectMThird Low | 334 | 334 | 100.0% | 0.940 |
| DirectMThird Middle | 333 | 333 | 100.0% | 0.989 |
| LongestLegMThird High | 333 | 333 | 100.0% | 1.020 |
| LongestLegMThird Low | 334 | 334 | 100.0% | 0.971 |
| LongestLegMThird Middle | 333 | 333 | 100.0% | 0.987 |
| StartRegion LHH | 451 | 451 | 100.0% | 0.986 |
| StartRegion LLH | 549 | 549 | 100.0% | 0.998 |
| InitialDirection +X | 121 | 121 | 100.0% | 1.055 |
| InitialDirection +Y | 241 | 241 | 100.0% | 0.967 |
| InitialDirection +Z | 161 | 161 | 100.0% | 0.962 |
| InitialDirection -Y | 246 | 246 | 100.0% | 1.009 |
| InitialDirection -Z | 231 | 231 | 100.0% | 0.990 |

DirectMThird ranks the 1,000 nominal route lengths into thirds. LongestLegMThird uses each route’s longest target transition, including the first move. Direction is the signed dominant axis of the initial offset. Region labels use low/high halves of the XYZ workspace in order. Small groups provide limited evidence. See legs.csv for individual transition distances and subgroups.csv for seed and starting-coordinate breakdowns.

## Failure review

No failed routes were observed. No fine-tuning is recommended. The sample does not establish a zero population failure rate.

## Reproduction and safeguards

Checkpoint step1500.mat, gain 1.60 and actual remaining time. Deterministic actions, unchanged 400-step deadline and ±0.01 rad joint limits. Dataset checksum 522b94fb4bc32df0e6ac945081373c2a8cef9aeb4252440fbc6c809c7b500388. The 1,000 route signatures and their ordered target sequences were disjoint from the 842 archived four-target signatures and 831 distinct sequences available in the historical registry. Overlap screening used ten decimal places. No official assessment data were accessed.

Evaluation used 143,474 environment transitions. No training steps or replay writes. The ledger remains 290,500 confirmed plus 5,000 reserved, leaving 4,500 available under the provisional cap. The official 30 routes remain sealed.

Figures: [Outcomes](outcomes.png), [motion](motion.png), [coverage](coverage.png). Per-seed folders contain raw traces and route records. See integrity.csv for worker hashes and manifest.json for file fingerprints.
