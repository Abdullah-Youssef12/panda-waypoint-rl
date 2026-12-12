# TD3 in this repo: what it is and how it compares with SAC

For Abdullah (SAC) and anyone comparing the two agents. Written 12 Dec 2026, by the Claude TD3 backend worker. Detail lives in [CONTRACT.md](CONTRACT.md) (files and functions), [TUNING.md](TUNING.md) (every run and why), [SPEED.md](SPEED.md) and the gate reports.

## Same as SAC (shared)

- **Task:**
  - environment code (`src/env`), `taskStep` and `taskReset`;
  - four ordered waypoints, 2 cm tolerance, hold (dwell), 400 steps maximum;
  - joint-limit and self-collision checks unchanged.
- **Actions:** 7 joint increments, ±0.01 rad each.
- **Networks:** the starter sizes (`cfg.hiddenUnits = 128`), built by the shared `makeTD3`.
- **Budget:** 300,000 steps, split 0.20/0.30/0.50 over three curriculum stages, exactly as `train_agent` does.
- **Seeds:**
  - training 31/32/33 (one per stage);
  - agent 401;
  - development evaluation 201 (10 cases);
  - **301 never used** (final evaluation, kept for the end).
- **Evaluation:** frozen greedy policy, no exploration, through the shared `evaluateCases` and `rolloutCase` (same trace columns, same `Termination` values).
- **`config/projectConfig.m` and the environment code:** not edited (the one shared-code edit is item 4 below). TD3 changes go in per run, as overrides recorded in each run's `run.json`.

## Different from the shared setup

1. **Reward weights (this one matters for the comparison).** TD3's Progress 3 runs use the "v2" weights, picked by a rule written before the result (TUNING.md section 1):

   | Weight | Shared `projectConfig` | TD3 runs (v2) |
   |---|---|---|
   | `progressPerMetre` | 20 | **50** |
   | `waypoint` | 4 | **10** |
   | `hold`, `success`, `actionChange`, `stepCost`, `failure`, `timeout` | 0.05, 8, 0.01, 0.01, 12, 4 | same |

   The course rule is the same reward for both agents, so **SAC has to train with these two weights too**, or both go back to the shared ones. That is a team decision (it changes the shared reward); nothing in the repo changes it for SAC.
2. **TD3-only agent settings** (these don't need matching; SAC keeps its own options):
   - exploration noise std 0.003 rad, decaying (1e-5) to a 0.001 floor; the default 0.316 saturated 97.5 % of actions;
   - target smoothing 0.002 rad, clip ±0.005;
   - buffer 1e6;
   - 2000 warm-start steps;
   - learning rate 1e-3 (run 1) or **3e-4 (run 2)**.
3. **Its own runner.** `scripts/td3/td3_train.m`, instead of `train_agent("td3",…)`, adds:
   - live status, telemetry CSVs and per-step traces;
   - checkpoints, safe stop and continuation;
   - code and config fingerprints.

   The stage loop, budget split, case sampling and `train()` call are the same as `train_agent`.

4. **One shared-script edit: `scripts/training/train_agent.m`, +4 lines (commit 1e04f4a).**
   - What it does: if a stage ends short of its step budget, it saves the partly trained agent to `stopped-agent.mat` in the run folder, just before the existing assert fails. Before the edit, that agent was lost.
   - What stays the same: the assert is unchanged, so a short stage still fails. A normal run never reaches the new lines, so SAC training is the same: a SAC smoke run with the edited file and one with the original file gave identical weights, all 94,480 parameters (`GATE2.md` section 6).
   - Why it stays: `sharedSourceFingerprint` hashes this file, and TD3 runs 1 and 2 recorded the edited version. Reverting it would make the evaluator refuse those runs. SAC runs for the final comparison should be trained with this version of the file.

## What SAC needs to match TD3

```matlab
cfg = projectConfig;
cfg.reward.progressPerMetre = 50;   % only if the team keeps TD3's v2 reward
cfg.reward.waypoint = 10;
% then the same 300k budget, stage shares and seeds 31/32/33, agent seed 401,
% and a frozen 10-case seed-201 evaluation for the progress comparison.
```

`train_agent("sac","assessed",cfg)` still requires `cfg.approved`, which only Ahmed sets. Report SAC's own option changes the way TUNING.md does: every run, with its reason.

## Where things stand (12 Dec, 04:40)

| Run | Change | Result |
|---|---|---|
| Run 1: `td3-dev-20261212-014624-317` | v1 agent settings + v2 reward, 300k | 15 waypoints in stage 1, then near-still timeouts; frozen evaluation 0/10, 0 waypoints, 0 violations |
| Run 2: `td3-dev-20261212-043248-131` | the same, learning rate 1e-3 → 3e-4 | running; the pre-registered reading is in TUNING.md section 5 |

`output/` is gitignored, so the run folders stay on Ahmed's laptop. The numbers above are in TUNING.md.

## Commit map (history reworded 12 Dec, 04:45)

The first TD3 commit message was reworded to the repo style, so every later TD3 commit got a new hash; the file contents are identical. Run folders (`run.json` `git.commit`), the evidence logs and notes written before the reword quote the old hashes. The old history is kept on the local branch `td3-workstation-before-reword`, which is not pushed.

| Old | New |
|---|---|
| 190c98a | bdf7cd8 |
| e835af1 | 1e04f4a |
| c6004dc | 1569f80 |
| def80de | 7138534 |
| 6941f43 | 60853ae |
| 18c7d11 | 658be08 |
| 6ce684b | f39ddf9 |
| 4e480e7 | 9aff75a |
| ad9caf4 | b9fa026 |
| aafb447 | c8d266f |
| 4dc4314 | 2ca1689 |
