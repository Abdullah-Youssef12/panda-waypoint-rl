# Progress 3 | Frozen SAC evaluation on tuning seed 201

The selected Approach 4 controller completed all four sequential waypoints in **10 of 10 tuning cases (100%)**. Each waypoint was completed in 10/10 cases, totaling 40 ordered holds. All 1,393 simulated steps passed the independent trace audit. There were zero collisions, joint-limit violations, timeouts or failed routes.

The mean final tool-center-point error was 0.999 cm (range 0.810–1.336 cm). Mean simulated completion time was 6.965 s (range 5.55–8.15 s). The mean sum of squared changes in applied joint increments was 0.0007016 rad² per route. The first change uses an initial zero increment.

## Per-route results

| Case | W1 held at s | W2 held at s | W3 held at s | W4 held at s | Final error (cm) | Squared changes (rad²) | Violations |
|---|---:|---:|---:|---:|---:|---:|---:|
| 201-001 | 2.65 | 5.10 | 6.35 | 8.15 | 1.336 | 0.0006507 | 0 |
| 201-002 | 1.90 | 3.65 | 5.95 | 8.15 | 0.844 | 0.0007724 | 0 |
| 201-003 | 1.95 | 3.00 | 4.55 | 6.55 | 0.810 | 0.0007726 | 0 |
| 201-004 | 2.65 | 4.20 | 5.75 | 7.80 | 0.844 | 0.0008785 | 0 |
| 201-005 | 1.35 | 2.60 | 4.45 | 6.75 | 1.030 | 0.0007973 | 0 |
| 201-006 | 1.85 | 3.25 | 4.70 | 7.00 | 1.083 | 0.0005235 | 0 |
| 201-007 | 1.15 | 2.60 | 3.50 | 5.65 | 0.847 | 0.0006062 | 0 |
| 201-008 | 1.55 | 3.25 | 5.00 | 6.45 | 1.067 | 0.0007299 | 0 |
| 201-009 | 1.20 | 2.70 | 4.55 | 5.55 | 0.908 | 0.0006163 | 0 |
| 201-010 | 2.10 | 4.10 | 5.55 | 7.60 | 1.219 | 0.0006685 | 0 |

## Protocol

MATLAB R2024b Update 5 regenerated all ten archived tuning cases exactly. The deterministic step1500.mat policy used 1.60× XYZ offsets and the actual remaining fraction. Each waypoint required ten consecutive 0.05 s intervals with both endpoints within 2 cm. The simulator enforced ±0.01 rad per joint per step, self-collision and joint limits, and a 400-step deadline. The saved weights, all 51,500 replay entries and the checkpoint checksum matched after evaluation. Training cost was zero.

Seed 201 is the local tuning set previously used during development. The official 30-case comparison is pending. The local configuration remains provisional.

![Position error](position-errors.png)

![Ordered hold completion](waypoint-completion.png)
