# TD3 tuning log and the Progress 3 reward choice (12 Dec 2026)

Claude ran everything below on Ahmed's laptop with native MATLAB R2026a. Every TD3 development run is listed, failed ones included, for the Progress 3 failure-modes section. Seed 301 was never used. Run folders are under `output/` (gitignored); copies of the 30k runs are in `docs/td3/evidence/tuning/`.

## 1. Selection rule for v1 vs v2 (written 12 Dec 2026, 01:25, before v2's results)

Ahmed's rule, via Helios. It's applied to the two 30k development runs `dev-tuned-v1` and `dev-tuned-v2-reward`, which share agent settings, budget, cases and seeds 31–33. Returns aren't compared, because v2's reward weights differ. The metrics are fixed here, before any v2 result is read:

1. **More waypoints completed:** the sum of `Waypoints` over all training episodes of the run (`episodes.csv`).
2. **If tied:** the lower median `MinErrorM` over the **stage-3 episodes** (same seed-33 case set in both runs, the final curriculum stage).
3. **If still tied:** fewer constraint violations, i.e. episodes ending in `joint_limit` or `self_collision`, over the whole run.
4. **If neither run learns** (0 waypoints in both), keep v2 (stronger pull to the target) and say so.

The reward chosen here becomes the team's reward: Progress 4's SAC uses the same reward, budget and seeds.

## 2. Outcome

RESULT_PENDING
