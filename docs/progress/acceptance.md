# Milestone release checklist

| Release | Lead | Verifier | Evidence |
|---|---|---|---|
| Progress 1 | ahmed-211 | yousef604 | FK plots and table, task formulation, SAC and TD3 justifications, team plan through Progress 2 |
| Progress 2 | nada-morgan7 | Abdullah-Youssef12 | At least 20 collision-free resets, clipping and both violation terminations, two scripted action traces with plots, 30-case random baseline |
| Progress 3 | HamzaAlabiad | nada-morgan7 | Frozen SAC checkpoint, curriculum settings, seeds and steps, all learning curves, 10 frozen tuning cases, failure evidence and responses |
| Progress 4 | Abdullah-Youssef12 | ahmed-211 | Matched TD3 run, IK adaptation, frozen comparison of all three controllers on the same 30 unseen cases, raw failures and aggregate metrics, method analysis |

Members attach evidence to their own PRs. For the final comparison, report waypoint completion, position errors, joint-limit and collision failures, action smoothness, simulated time and wall times, including training wall times and machine details. After the verifying teammate checks a clean checkout, the release lead records the commit hash and publishes one team bundle. Keep diagnostic and provisional runs clearly labeled.
