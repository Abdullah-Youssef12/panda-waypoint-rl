# TD3 tuning log and the Progress 3 reward choice (12 Dec 2026)

Claude ran everything below on Ahmed's laptop with native MATLAB R2026a. Every TD3 development run is listed, failed ones included, for the Progress 3 failure-modes section. Seed 301 was never used. Run folders are under `output/` (gitignored); copies of the 30k runs are in `docs/td3/evidence/tuning/`.

## 1. Selection rule for v1 vs v2 (written 12 Dec 2026, 01:25, before v2's results)

Ahmed's rule, via Helios. It's applied to the two 30k development runs `dev-tuned-v1` and `dev-tuned-v2-reward`, which share agent settings, budget, cases and seeds 31–33. Returns aren't compared, because v2's reward weights differ. The metrics are fixed here, before any v2 result is read:

1. **More waypoints completed:** the sum of `Waypoints` over all training episodes of the run (`episodes.csv`).
2. **If tied:** the lower median `MinErrorM` over the **stage-3 episodes** (same seed-33 case set in both runs, the final curriculum stage).
3. **If still tied:** fewer constraint violations, i.e. episodes ending in `joint_limit` or `self_collision`, over the whole run.
4. **If neither run learns** (0 waypoints in both), keep v2 (stronger pull to the target) and say so.

The reward chosen here becomes the team's reward: Progress 4's SAC uses the same reward, budget and seeds.

How the rule is run: rule 1 decides if the waypoint totals differ. If both totals are 0, rule 4 decides. Otherwise rules 2 and 3 break the tie. The script that applies it and launches the Progress 3 run is `docs/td3/evidence/tuning/select-and-launch.m`. Rule 2 and 3 numbers are reported either way.

## 2. Outcome

Applied on 12 Dec 2026, about 01:46, by `docs/td3/evidence/tuning/select-and-launch.m` (log line: `RULE v1 waypoints=0 medianMinErrS3=0.0743 violations=23 | v2 waypoints=0 medianMinErrS3=0.0790 violations=24`).

| Metric (rule) | v1 (`td3-dev-20261212-010204-655`) | v2 (`td3-dev-20261212-011915-595`) |
|---|---|---|
| Waypoints over all episodes (1) | 0 | 0 |
| Median stage-3 `MinErrorM` (2) | 0.0743 m | 0.0790 m |
| Joint-limit + self-collision episodes (3) | 23 | 24 |

**Choice: v2** (`progressPerMetre` 50, `waypoint` 10; everything else as the shared reward), by **rule 4**: neither run reached a waypoint. Rules 2 and 3 would have favoured v1 by small margins (4.7 mm and one episode), but the rule as written sends a 0–0 waypoint tie to rule 4. Neither result is evidence that one reward learns better than the other at 30k steps.

Comparison with the 30k baseline (per stage: episodes, outcomes, mean progress reward, best and median min-error, waypoints; whole-run steps/s from `trainingSeconds`). Full table: `docs/td3/evidence/tuning/baseline-v1-v2.csv`; plot `baseline-v1-v2-30k.png`.

| Run | Stage | Episodes | Timeout / joint limit / self-collision / truncated | Mean progress reward | Best / median min-error (m) | Waypoints | Steps/s |
|---|---|---|---|---|---|---|---|
| baseline | 1 | 15 | 15 / 0 / 0 / 0 | −2.50 | 0.0085 / 0.033 | 0 | 16.4 |
| baseline | 2 | 23 | 22 / 0 / 0 / 1 | −2.05 | 0.0072 / 0.031 | 1 | |
| baseline | 3 | 38 | 37 / 0 / 0 / 1 | −1.48 | 0.0101 / 0.063 | 0 | |
| v1 | 1 | 28 | 4 / 15 / 8 / 1 | −9.14 | 0.0240 / 0.048 | 0 | 30.8 |
| v1 | 2 | 23 | 22 / 0 / 0 / 1 | −0.68 | 0.0194 / 0.065 | 0 | |
| v1 | 3 | 38 | 37 / 0 / 0 / 1 | −0.14 | 0.0232 / 0.074 | 0 | |
| v2 | 1 | 29 | 4 / 16 / 8 / 1 | −22.48 | 0.0326 / 0.047 | 0 | 23.9 |
| v2 | 2 | 23 | 22 / 0 / 0 / 1 | −1.49 | 0.0218 / 0.064 | 0 | |
| v2 | 3 | 38 | 37 / 0 / 0 / 1 | −0.36 | 0.0230 / 0.079 | 0 | |

No run had a success. v2's progress reward is on a 2.5× larger scale (50 vs 20 per metre), so its progress rewards are not comparable to the other two in absolute terms; progress in metres per episode is in the CSV (`MeanProgressM`). The `truncated` episode per stage is the episode cut at the stage budget.

## 3. Trial log (every TD3 run, failed ones included)

All runs use the starter network sizes, `maxIncrement` ±0.01 rad, training seeds 31/32/33 per stage, agent seed 401 and stage shares 0.20/0.30/0.50. "Defaults" means the starter TD3 options; "v1" means Ahmed's approved TD3-only agent overrides (exploration std 0.003 → min 0.001, decay 1e-5; target smoothing std 0.002 (min 0.002), clip ±0.005; learn rates 1e-3; buffer 1e6; 2000 warm-start steps). `TargetSmoothStdMin` 0.002 is an addition of ours: R2026a's default floor (0.1 rad) would otherwise override the approved 0.002.

| Run folder (`output/`) | Name | Purpose | Steps | Result | Notes |
|---|---|---|---|---|---|
| `td3-smoke-20261211-233909-580` | baseline-defaults | first smoke of the runner | 300 of 600 | **failed** at the stage-2 end | "JSON syntax error … found ''": the runner read a JSON file that was empty at that moment; `state.json` was left unreadable. Fixed in the runner before the next smoke |
| `td3-smoke-20261211-234345-998` | baseline-defaults | smoke, 600 steps | 600 | completed | 1.0 steps/s: first run pays model/cache setup; 600 steps never learn (no episode end after the last cut) |
| `td3-smoke-20261211-235423-116` | (train_agent) | smoke through the shared `train_agent` path | 600 | completed, old layout | no `state.json`/`run.json`: written by `train_agent` itself, not the TD3 runner |
| `td3-smoke-20261212-000250-043` | baseline-defaults | smoke after fixes | 600 | completed | 10.8 steps/s |
| `td3-dev-20261212-001224-658` | gate1-short | Gate 1 short run | 3000 | completed | 50 steps/s (overlapped other MATLAB work) |
| `td3-dev-20261212-002232-392` | gate1-short | Gate 1 short run, alone | 3000 | completed | 113 steps/s, 148 learn calls |
| `td3-dev-20261212-002906-604` | dev-tuned-v1-short | v1 settings, short | 3000 | completed | 39 steps/s, 233 learn calls; learning starts at step 2019 (warm start) |
| `td3-dev-20261212-003049-887` | baseline-defaults | 30k baseline | 30000 | completed | 16.4 steps/s (whole-run average); actions saturated at ±0.01 rad 97.5 % of steps; 1 waypoint in the run |
| `td3-dev-20261212-005208-153` … `005844-346` (4 runs) | gate1-short | Gate 2 resume tests from ckpt-600/1000/1500/2300 | 3000 each | completed | stage-boundary resumes exact; mid-stage (ckpt-1000) differs by 0.17 (actor update parity) |
| `td3-dev-20261212-005911-993` | gate2-warm | Gate 2 warm start | 1200 | completed | labelled `kind=warm-start` |
| `td3-dev-20261212-010038-519` | gate2-stop | Gate 2 stop request | 1620 of 6000 | **stopped** (by design) | 10.1 s stop latency; checkpoint `ckpt-0001620 (stop)`, no `policy.mat` |
| `td3-dev-20261212-010326-839` | gate2-stop | Gate 2 resume after the stop | 6000 | completed | continues at episode 6, stage-2 step 420 |
| `td3-dev-20261212-010204-655` | dev-tuned-v1 | 30k, v1 agent settings | 30000 | completed | 30.8 steps/s (whole-run average; overlapped Gate 2 and SAC checks); 0 waypoints; 15 joint-limit, 8 self-collision episodes early, then all timeouts |
| `td3-dev-20261212-011915-595` | dev-tuned-v2-reward | 30k, v1 settings + reward progressPerMetre 50, waypoint 10 | 30000 | completed | 23.9 steps/s (whole-run average); 0 waypoints; 16 joint-limit, 8 self-collision episodes in stage 1, then all timeouts. Its worker printed two `onCleanup` warnings at exit because `td3_train.m` was edited while it ran; `run.lock` was left behind (stale, process gone) and is kept as found |
| `td3-dev-20261212-014624-317` | p3-td3-300k-v2 | Progress 3 run: fresh, v1 agent settings + v2 reward, launched by `select-and-launch.m` | 300000 | completed 04:01:46 (8126 s, 36.9 steps/s whole-run) | 764 episodes; 15 waypoints, all in stage 1; 0 successes; 16 joint-limit, 8 self-collision; frozen seed-201 evaluation `td3-eval-20261212-042104-338`: 0/10 successes, 0 waypoints, 0 violations, median final error 0.0985 m. Details: section 5. Also: checkpoints every 10k; `run.json.source` records TD3 digest `5368e931…`, commit `6941f43`, uncommitted TD3 diff empty (only the GUI folder and `td3_replay.m`, owned by Hephaestus, untracked); copies under `source/` |
| `td3-dev-20261212-043248-131` | p3-td3-300k-v2-lr3e-4 | Progress 3 run 2: fresh, as run 1 but actor and critic learning rate 3e-4 (section 5), launched by `td3_launch` | 300000 | completed 05:51:32 (4716 s, 62.3 steps/s whole-run) | 768 episodes; 66 waypoints, all in stage 1; 0 successes; frozen seed-201 evaluation `td3-eval-20261212-055213-496`: 0/10 successes, 0 waypoints, 0 violations, median final error 0.0987 m. Details: section 6 |
| `td3-dev-20261212-055814-020` | check-actorl2-0-20k | mechanism check for run 3: run 2 settings + actor L2 0, 20k budget (stage 1 only 4k), launched with the `ActorL2Regularization` key not yet committed (its `source/` records that diff) | 20000 | stopped at 7,640 by STOP_REQUEST (kept MATLAB light for the runner) | actor weight norm 13.34 → 13.81, no decay; 2 waypoints; 18 joint-limit, 31 self-collision. Details: section 7. Not a result |
| `td3-dev-20261212-100303-651` | p3-td3-300k-v2-lr3e-4-actorl2-0 | run 3: run 2 + actor L2 0 (section 7) | 300000 | **died** at about 11:54 (runner process cut off); last checkpoint `ckpt-0160083`, episodes to 164,977 | 1,379 episodes, almost all self-collisions; frozen seed-201 evaluation `td3-eval-20261212-144122-614` on `ckpt-0160083`: 0/10 successes, 0 waypoints, 10/10 self-collisions, median final error 0.295 m. Details: section 8 |
| `td3-dev-20261212-165606-802` | p4-td3-300k-v3-bundle5 | run 4: five TD3-only changes as one bundle (section 9) | 300000 | **stopped** at 29,720 by STOP_REQUEST | 102 episodes: 79 joint-limit, 7 self-collision, 14 timeouts, 1 success, 16 waypoints; from 20k every episode ended at a joint limit. Details: section 10 |
| `td3-dev-20261212-172907-282` | p5-td3-300k-v3-barrier | run 5: run 4 + soft joint-limit barrier (section 10) | 200,360 of 300,000 | **stopped** at 200,360 by STOP_REQUEST (Ahmed's choice, 22:40); stages 60,000 / 90,000 / 50,360 of 150,000; last checkpoint `ckpt-0200360`, no `policy.mat` | 1,436 episodes: 1,122 successes, 192 timeouts, 75 self-collision, 44 joint-limit, 3 truncated; 8.4 steps/s whole-run. Frozen seed-201 evaluation `td3-eval-20261213-000840-789` on `ckpt-0200360`: 10/10 successes, 40/40 waypoints, 0 violations, median final error 0.0119 m. A tuning result, not a 300k run. Details: section 10 |
| `td3-dev-20261213-035345-755` | p5-td3-300k-v3-barrier-finish | run 5 continued from `ckpt-0200360` with its own spec to the 300k budget (Ahmed, 13 Dec ~03:50) | 200,360 → 300,000 | completed 10:14 | stage 3 finished; frozen seed-201 evaluation `td3-eval-20261213-101828-994`: 10/10, 40/40 waypoints, 0 violations, median final error 0.0075 m; seed-1201 1,000-route check `td3-eval-20261213-103316-866`: 1,000/1,000, 0 violations, median final error 0.0091 m. Some joint at the full ±0.01 rad bound in every evaluated route. Details: section 11 |
| `td3-dev-20261213-181133-104` | p6-td3-300k-smooth-fast | run 6: run 5 + action filter 0.3 + waypoint number hidden + 60 learning calls every 100 steps (section 11) | 300000 | completed 04:04, 14 Dec (35,367 s training) | 1,948 episodes; stage last-50 success 26 / 68 / 96 %. Frozen seed-201 evaluation `td3-eval-20261214-040534-720`: 10/10, 40/40 waypoints, 0 violations, median final error 0.0090 m, smoothness C 0.97 ×10⁻³ rad² (run 5: 7.91). Seed-1201 check `td3-eval-20261214-040536-583`: 995/1,000 (3,995/4,000 waypoints); the 5 failures are self-collisions after waypoint 3, 0 joint-limit; median final error 0.0116 m; C 0.99 ×10⁻³ rad² (run 5: 7.81); largest increment reaches the 0.01 rad bound in 5 routes. Selected for Progress 3. Details: section 11 |

## 4. Failure modes seen so far

- **Baseline (starter TD3 options) saturates.** The starter exploration noise (standard deviation 0.316 rad with decay rate 0, so it stays at 0.316; its minimum is 0.1 rad; both recorded in `run.json.agentOptions`; against a ±0.01 rad action) clips almost every action to the bound: 97.5 % of steps at ±0.01 rad. The arm moves at full speed in noise-chosen directions; only 1 waypoint in 30k steps, and learning costs 0.25 s per call, so the run is slow (16.4 steps/s whole-run average).
- **v1 drives into limits, then stops moving.** With exploration scaled to the action (std 0.003) saturation falls to under 0.1 %. Early episodes end on joint limits (15) and self-collisions (8); after that the policy learns that small motions avoid the failure penalty and settles into near-still timeouts (mean |increment| 0.002 rad), with progress reward near 0.
- **v2 (stronger reward) fails the same way.** Raising progressPerMetre 20 → 50 and waypoint 4 → 10 did not change the pattern: 24 safety terminations in stage 1 (16 joint limit, 8 self-collision; v1 had 23), then 37 of 38 stage-3 episodes time out with near-zero motion. Stage-3 median min-error 0.079 m (v1 0.074 m); best min-error over the run 0.022 m, just outside the 0.02 m position tolerance (v1 0.019 m in stage 2: inside it once, but without holding the dwell, so no waypoint). Within 30k steps neither reward gets the policy to commit to a target. The last ten episodes of v1 and v2 are near-identical (same cases, same min-errors within 1 mm), which suggests the policy has collapsed to a near-still action rather than a reward-specific behaviour.

## 5. Run 1 (300k) result and the run 2 change (written 12 Dec 2026, before run 2 started at 04:32:56; commit aafb447)

**Run 1** (`td3-dev-20261212-014624-317`, v1 agent settings + v2 reward). Per stage, from the runner's log (`notes/td3-workstation-20261211/runs/full-run-log.md`):

| Stage | Steps | Episodes | Waypoints | Timeout / joint limit / self-collision | Median min-error (m) | Saturation |
|---|---:|---:|---:|---|---:|---:|
| 1 | 60000 | 164 | 15 | 139 / 16 / 8 | 0.036 | 0.28 % |
| 2 | 90000 | 225 | 0 | 225 / 0 / 0 | 0.066 | 0 % |
| 3 | 150000 | 375 | 0 | 375 / 0 / 0 | 0.096 | 0 % |

What the evidence says: the agent **did learn something in stage 1**. After the early safety failures (all 24 were in the first ~19k steps), it reached 15 waypoints and its median min-error fell to about 0.029 m by step 57k. Then it **got worse while still training**: 0 waypoints in stages 2 and 3, median min-error rising 0.036 → 0.066 → 0.096 m, actions shrinking until none reach the bound. The frozen policy repeats this: every evaluation case times out with its final error equal to, or within 3 mm of, its minimum (near-still arm). The stage-2 and stage-3 targets are new cases, but the error rose within stage 3 as well (last-50 median 0.098 m), so the drop isn't only harder targets. Exploration noise sits at its floor (0.001 rad, 10 % of the bound, the TD3 reference fraction) through stages 2–3, and the reward pays for moving towards the target (v2: up to about +1 per step for full-speed progress, against −0.01 for standing still). So "no signal to move" doesn't explain it. The pattern points to the learner itself: a deterministic actor that drifts to a flat, near-still optimum (Artemis's note: Matheron et al.'s deadlock), driven by bursts of up to 100 minibatch updates per episode end at learning rate 1e-3.

**Run 2 change (one TD3-only change): actor and critic learning rate 1e-3 → 3e-4**, both together, the pair used by the TD3 authors' reference code and Li et al.'s Panda joint-reach setup (Artemis ranks it the first TD3-only option). Everything else is exactly run 1:

- the same v1 exploration and smoothing settings, buffer 1e6, warm start 2000;
- the same v2 reward weights (progressPerMetre 50, waypoint 10);
- the same 300k budget, stage shares, seeds 31/32/33 and agent seed 401;
- the same environment and shared config, untouched;
- no seed 301.

Why this one:
- It targets the observed failure, learned-then-lost under continued training, with no change to the task, the reward or the comparison rules.
- It costs nothing in speed, so the run fits before 10 AM.

Not chosen:
- **Batch 256:** roughly doubles learning time, so it would risk the deadline, and it changes the learning work as well.
- **A different reward:** shared with SAC, and Ahmed said no environment changes.
- **More exploration noise:** its floor already matches the TD3 reference fraction, and run 1's frozen greedy policy is still.

**Pre-registered reading** (applied to run 2 against run 1, same metrics as the selection rule):
1. more training waypoints over the run (run 1: 15);
2. then fewer frozen seed-201 evaluation timeouts (more successes or waypoints; run 1: 0/10, 0 waypoints);
3. then a lower stage-3 median min-error (run 1: 0.096 m).

Run 2 counts as "fixing run 1's failure" only if it keeps or improves its stage-1 waypoints **and** reaches at least one waypoint in stage 2 or 3. A lower learning rate can also just learn more slowly. If run 2 has fewer stage-1 waypoints and nothing later, that is the result, reported as is.

## 6. Run 2 (learning rate 3e-4) training result (written 12 Dec 2026, 05:55; frozen evaluation added at 06:01)

Per stage, computed from run 2's `episodes.csv`, the same way as run 1's table (the same computation on run 1's file gives exactly the run 1 numbers above):

| Stage | Steps | Episodes | Waypoints | Timeout / joint limit / self-collision | Median min-error (m) | Saturation |
|---|---:|---:|---:|---|---:|---:|
| 1 | 60000 | 168 | 66 | 125 / 17 / 25 | 0.023 | 0.74 % |
| 2 | 90000 | 225 | 0 | 225 / 0 / 0 | 0.066 | 0 % |
| 3 | 150000 | 375 | 0 | 375 / 0 / 0 | 0.096 | 0 % |

Stage 1 has one truncated episode as well (the cut at the stage budget), as in run 1.

**The pre-registered reading, applied:**
1. **Training waypoints: run 2 is better.** It reached 66 waypoints against run 1's 15, including 6 episodes with 2 waypoints, and its stage-1 median min-error is 0.023 m against 0.036 m. The waypoints continue through stage 1 (23 of them after step 40k; the last at step 52,436).
2. **Frozen seed-201 evaluation: no change.** `td3-eval-20261212-055213-496` (case identity passes): 0/10 successes, 0 waypoints, 0 violations, all 10 timeouts, median final error 0.0987 m (run 1: 0.0985 m). The frozen policy outputs the **same tiny action on every case**: mean |increment| 5.3e-6 rad and max 8.3e-6 rad, identical on all 10 cases (run 1: 1.4e-5 rad, also identical across cases), about 1/2000 of the 0.01 rad bound. An action that does not depend on the observation means the actor has stopped using its input; section 7 traces why.
3. **Stage-3 median min-error:** 0.096 m, the same as run 1 (last-50 median 0.098 m in both runs).

**Did it fix run 1's failure? No.** It improves stage 1, but stages 2 and 3 reach no waypoint, and they show the same near-still pattern as run 1 (mean |increment| 0.0008–0.0009 rad, no action at the bound). So the lower learning rate made stage-1 learning better, but it did not stop the collapse once the stage-2 targets begin.

**Safety:** all 42 joint-limit and self-collision episodes happened in the first 10,036 steps, during exploration before and just after learning starts. There were none after that, in any stage. Run 1 had 24 in its first ~19k steps.

**Speed:** 62.3 steps/s whole-run against 36.9 for run 1. Run 2 ran alone on the machine; run 1 shared it with other checks for part of its time. This is not an effect of the learning rate.

What a run 3 would test is open, and is decided with the frozen evaluation in hand. The collapse starts at the stage-2 change of targets in both runs, so the next question is about the curriculum shift and the actor's response to it, not about stage-1 learning. No environment or reward change is made without Ahmed.

## 7. Why stages 2 and 3 go still, and the run 3 change (first written 12 Dec 2026 at 06:02 in 55cf530; revised about 06:25 after Nyx's run 3 preflight review `docs/td3/review/nyx-20261212-run3-preflight.md`; before any run 3; pre-registered)

Evidence for this section is in `docs/td3/evidence/run3-prereg/`:
- `actor-probe.csv` and `actor-probe.log`: the output of `scripts/td3/td3_actor_probe.m`, run on the fresh agent and on every checkpoint of runs 1 and 2 and of the L2-off check run. The probe's header defines every column.
- `launch-dry-run.log`: a dry run of the exact run 3 launch file.
- `scratch-probe.m` and `scratch-probe2.m`: the first, uncommitted probes behind 55cf530. The committed probe reproduces their numbers, for example run 2's actor norm 2.26/0.59/0.0014 at 10k/20k/60k and its mean |a| 0.0034 at 10k.

**What changes at the stage-2 boundary (step 60k)**, read from the saved files of runs 1 and 2:
- **Cases:** stage 1 is one case repeated (`31-001` in every one of run 2's 168 stage-1 episodes; `sampleCases.m`: "Stage 1 deliberately repeats one easy route"). Stage 2 has 50 different cases and stage 3 another 50, with the route spread scaled by 1.45.
- **Segment lengths:** stages 1 and 2 use the same range, 0.045–0.105 m; stage 3 uses 0.060–0.165 m. So at the stage-2 boundary only the case variety changes.
- **Exploration noise:** it decays smoothly and has no step at the boundary. With std 0.003 and decay 1e-5 per step, it is 0.00165 rad at 60k and reaches its 0.001 floor at step 109,861.
- **Buffer:** 1e6 transitions, never full in 300k steps. At the boundary it holds all 60k stage-1 transitions (one case), and it keeps them all to the end.

**What the actor is doing by the boundary: it has stopped.** Frozen, noise-free probe on the start observations of the 10 seed-201 stage-3 cases:
- *The frozen policies output one constant tiny action.* At run 2's final checkpoint the greedy action has mean |a| 5.3e-6 rad and a spread of exactly 0 across the 10 observations; its seed-201 evaluation shows the same 5.3e-6 rad on every case. Run 1 gives 1.4e-5 rad, again with spread 0 and the same in its evaluation. An output that does not change with the observation is what a network with near-zero weights gives: only the biases are left.
- *Its weights shrink during stage 1.* Actor weight norm (all learnable parameters) and greedy mean |a| in rad:

  | Checkpoint | Fresh | ~10k | ~20k | ~30k | ~40k | ~50k | 60k | 150k | 300k |
  |---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
  | Run 1 actor norm | 13.34 | 0.36 | 0.015 | 0.0016 | 0.0005 | 0.008 | 0.0009 | 0.0002 | 0.0045 |
  | Run 2 actor norm | 13.34 | 2.26 | 0.59 | 0.16 | 0.097 | 0.025 | 0.0014 | 3e-5 | 0.0016 |
  | Run 2 greedy mean \|a\| | 0.0027 | 0.0034 | 0.00035 | 0.00034 | 0.00028 | 5e-5 | 3e-6 | 9e-8 | 5e-6 |

  The checkpoint ids are `ckpt-00x0055` for run 1 and `ckpt-00x0036` for run 2, then `ckpt-0060000`, `ckpt-0150000` and `ckpt-0300000`; every checkpoint is in the CSV. Over the same span the critics' norm grows (run 2: 10.1 → 17.1), and Q1(s, 0) falls to about −3.1 in run 2 by 300k (run 1: −2.2), roughly the value of a still arm. The critic's action slope at a = 0, at the bound's scale, falls from 0.0018 (fresh) to 2e-4 at 10k in run 2, and to 2.1e-5 at 40k and at most 6e-6 from 50k onward. In run 1 it is at most 5e-7 from 10k on. Most of these later values are 0 in the CSV, which means below the probe's single-precision resolution.
- *Actions in training look like exploration noise alone.* Run 2's training mean |increment| is 0.0014 rad at the end of stage 1, against 0.0013 for noise alone, E|N(0, 0.00165)|. From about 110k it is 0.0008 rad, against E|N(0, 0.001)| = 0.0008.

**Leading hypothesis: weight decay shrinks the actor; run 3 tests it.** In R2026a, `rlOptimizerOptions` defaults to `L2RegularizationFactor` 1e-4 with Adam, for the actor and for both critics; runs 1 and 2 record these values in `run.json`. The proposed mechanism:
- The ±0.01 rad output scaling multiplies the actor's Jacobian by 0.01, other derivatives held fixed. The L2 term on the weights carries no such factor. This is a structural argument; the size of the policy gradient in these runs has not been measured.
- When the critic's action slope is small, the L2 term can make up most of the actor's gradient. Adam rescales steps by the running gradient size, so those steps can stay near the learning rate in size and point towards zero. Adam does not guarantee this for every weight or every update.
- This is consistent with the data above: the actor norm falls fastest at learning rate 1e-3 (run 1), more slowly at 3e-4 (run 2), and in both runs it falls to about zero within stage 1. Run 2's better stage 1 (66 waypoints against 15) fits a slower decay, but the comparison does not prove that the decay rate caused it.
- On this reading the stage-2 boundary coincides with an actor that has already stopped; the boundary itself doesn't cause it. This revises the last paragraph of section 6.
- The TD3 authors' reference code gives its Adam optimisers no weight decay.

Not shown by the evidence: that the decay alone causes the failure. The critic's flat action slope could also come first, for other reasons, with the decay only finishing the job. Run 3 separates the two: with no L2 on the actor, a flat critic should leave a large but uninformed actor, not a zero one.

**Run 3 change (one TD3-only change): actor L2 regularisation 1e-4 → 0** (override key `ActorL2Regularization`; `CriticL2Regularization` exists too but stays at the default). Everything else is exactly run 2:
- the v1 exploration and smoothing settings, buffer 1e6, warm start 2000;
- actor and critic learning rate 3e-4;
- the v2 reward weights (progressPerMetre 50, waypoint 10);
- 300k budget, stage shares, checkpoints every 10k, traces every 20, monitor off, fresh start;
- seeds 31/32/33 and agent seed 401;
- environment and shared config untouched; no seed 301.

**Launch file: `scripts/td3/td3_run3_launch.m`, the exact file to run.**
- It loads run 2's `spec.mat` and adds `ActorL2Regularization = 0`.
- It asserts that the new spec equals run 2's in every field except the name, the approval note and that one override, then runs `td3_preflight` and `td3_launch`.
- With `dryRun = true` it stops after the preflight. `launch-dry-run.log` shows the dry run at 9b213c1: every check passes.
- The launch is Helios's call under Ahmed's 10:00 rule.
- It costs nothing in speed.

**Short check of the setting** (`td3-dev-20261212-055814-020`, `check-actorl2-0-20k`): run 3's settings with a 20k budget, so stage 1 is only 4k steps. It is a check that the setting reaches training and stops the decay, not a matched ablation or a result. I stopped it at step 7,640 with a STOP_REQUEST, to keep MATLAB light while the runner ran its tests; the stop saves a checkpoint.
- **The setting reaches training:** both saved agents record actor L2 0, with the critics' still at 1e-4. Nyx found the full agent options differ from run 2's only in actor L2.
- **The actor does not shrink:** its norm goes 13.34 (fresh) → 13.48 at 4,000 → 13.81 at 7,640. Run 2 was at 2.26 by 10,036.
- **But its output is nearly constant and large:** greedy mean |a| 0.0050 rad at 4,000 and 0.0089 rad at 7,640 (89 % of the bound), with a spread across the 10 observations of only 1.2e-4 and 3.0e-5 rad. The fresh actor's spread is 1.1e-4 rad. So at 7,640 the actor is alive but barely depends on the observation, and it pushes the joints hard.
- **It hits more safety terminations early:** in its first 7,640 steps it ran 51 episodes, with 2 waypoints, 18 joint-limit and 31 self-collision terminations, saturation 17.3 % and mean |increment| 0.0056 rad (episode means; step-weighted 14.5 % and 0.0052 rad, from Nyx's review). Run 2's first 7,631 steps had 36 episodes, 2 waypoints, 17 joint-limit and 19 self-collision terminations, saturation 4.8 % and 0.0041 rad. This is not a like-for-like comparison: the check's stage 2, with its 50 varied cases, starts at 4k, while run 2 was still on its one stage-1 case.

Not chosen:
- **Critic L2 off as well:** the evidence is about the actor (the critics' norm grows), so this stays one change.
- **A smaller actor L2 (e.g. 1e-6):** zero is the reference setting and the cleaner test of the hypothesis.
- **A still lower learning rate:** on the hypothesis it slows the decay without removing it.
- **Rescaling the actor's output or its inputs:** this needs the network built by the shared `makeTD3`.
- **Curriculum or reward changes:** shared with SAC, so they are Ahmed's call.

**Pre-registered reading** (run 3 against run 2). Policy activity is judged only from frozen, noise-free actions: `td3_actor_probe` on run 3's checkpoints, with the same 10 seed-201 start observations. The training mean |increment| is not used, because it includes exploration noise.
1. **Mechanism (the hypothesis):** at `ckpt-0060000`, `ckpt-0150000` and `ckpt-0300000`:
   - actor norm above 1 (run 2: 0.0014, 3e-5, 0.0016);
   - greedy mean |a| at least 0.001 rad (run 2: 3e-6, 9e-8, 5e-6);
   - spread across the 10 observations at least 1e-4 rad, about the fresh actor's 1.1e-4 (run 2: 0, 0, 0).

   If the norm collapses anyway, the hypothesis is wrong. If the norm stays up but the spread stays near 0, the actor is alive but ignores its input; the decay was then not the only problem, and the check run already hints at this. Each is reported as found.
2. **Fix:** run 3 counts as fixing the stage-2/3 failure only if it reaches **at least one waypoint in stage 2 or 3** in training.
3. **Frozen seed-201 evaluation**, each measure reported separately against the same baseline for both runs (run 1 and run 2: 0/10 successes, 10/10 timeouts, 0 waypoints, 0 violations; median final error 0.0985 and 0.0987 m):
   - successes, where more is better;
   - timeouts, where fewer is better only when the episodes end in waypoints and success, not in safety terminations;
   - waypoints reached;
   - joint-limit and self-collision violations, where any is worse than run 2's 0;
   - median final error.
4. **Ranking**, after those: training waypoints over the run (run 2: 66), then stage-3 median min-error (run 2: 0.096 m).

**Possible outcomes:**
- If the actor stays alive and varies with the observation but stages 2 and 3 still reach no waypoint, the decay explained the stillness but not the whole failure. The next question is then generalising from the single stage-1 case, which is a shared curriculum matter for Ahmed.
- A live actor may move more and hit safety terminations for longer; the check run already shows this early. Safety terminations and saturation are reported per stage and set against run 2's 42, all in its first 10,036 steps. No safety check is changed.

## 8. Run 3 (actor L2 off): result and why it self-collides (written 12 Dec 2026, about 15:00; read-only, no training)

Run 3 is `output/td3-dev-20261212-100303-651`: the §7 spec, launched at 10:03:10. It died at about 11:54. The runner process that owned the MATLAB worker (PID 11172) was cut off, so this was not a fault of the run itself. Its last saved checkpoint is `ckpt-0160083`, and `episodes.csv` ends at step 164,977 after 1,379 episodes. There is no `ckpt-0300000` and no `policy.mat`.

Evidence is in `docs/td3/evidence/run3-collision/`:
- `coll3.m`, `coll3.log` and `coll3.csv`: the collision analysis, from `episodes.csv` (every episode) and the 70 saved traces (every 20th episode; 65 of them end in self-collision).
- `sens3.m` and `sens3.log`: `td3_actor_probe` on run 3, plus an input-sensitivity check of the actor.
- `ev3.log`: the frozen evaluation.

The link pairs come from `checkCollision(..., Exhaustive="on")` on the rejected candidate pose at the last step of each trace. This uses the same tree and skips as `pandaSafety`.

**Outcomes per stage**
| Stage | Episodes | Self-collision | Joint limit | Truncated | Waypoints (episodes with one) | Median steps at collision (p10–p90) | Median min-error | Median saturation |
|---|---|---|---|---|---|---|---|---|
| 1 (one case, 31-001) | 523 | 506 | 16 | 1 | 142 (125) | 112 (110–114) | 0.020 m | 0.47 |
| 2 | 728 | 694 | 33 | 1 | 5 (5) | 118 (112–124) | 0.066 m | 0.49 |
| 3 (to 164,977) | 128 | 128 | 0 | 0 | 0 | 117 (111–123) | 0.103 m | 0.52 |

Over the run, 1,328 of 1,379 episodes end in self-collision. In stages 1 and 2 it is 1,200 of 1,251.

**Answers**
1. **Link pairs:** every self-collision is the wrist folding onto link 5. In the 65 collision traces, the pairs are `panda_link5`/`panda_link7` in 57 and `panda_link5`/`panda_hand` in 8. The 8 link5/hand cases are all early stage-1 episodes (40 to 180); every trace from episode 200 onward is link5/link7.
2. **Joints driving into it:**
   - The greedy action is almost a fixed sign pattern at the bound: **(+, +, −, +, +, −, +)**.
   - Over the last 20 steps before contact, every joint is at the ±0.01 rad bound in 39–51% of steps. This includes exploration noise, so the split is about half.
   - The net move over those 20 steps is +0.16, +0.16, −0.18, +0.18, +0.14, −0.18, +0.14 rad for joints 1–7. Joints 2, 4 and 3, 6 hold the same sign in 100% of the traces.
   - The fold comes from joint 6 running down from its start of 1.50 rad (median 0.48 rad at contact) while joint 4 rises and joint 5 rotates. Seven joints moving at about 0.009 rad per step reach the fold after about 110 steps from the shared start posture. That is why the collision step is so tight: 110–114 in stage 1.
   - No joint is at a position limit at contact. The median contact posture is q = (1.02, 0.29, −1.01, −1.23, 0.98, 0.48, 1.89) rad.
3. **Reaching or passing:** the collision happens after the target is passed, not on the way to it:
   - In the traces, the error is smallest at a median of 9% of the episode, about step 10.
   - It then grows in every one of the 65 traces: from a median 0.212 m 20 steps before contact to 0.259 m at contact, a mean slope of +2.5 mm per step.
   - The active waypoint at contact is still the first in 59 of the 65 traces.
4. **Steps into the episode:** the median is 112 steps (5.6 s) in stage 1 and 117–118 in stages 2 and 3. The earliest is step 59 and the latest step 279.
5. **Stage 1's 142 waypoints are all followed by a crash in the same episode.** All 125 episodes that reached a waypoint (108 with one, 17 with two) end in self-collision, at a median of step 111. Stage 1's single case puts the first waypoint about 4 cm along the fixed sweep. The sweep passes through it and holds long enough to count, then carries on into the fold.

**What the actor does** (`sens3.log`, frozen and noise-free, on the 10 seed-201 start observations):
- **Pre-registered mechanism check (§7 item 1):**
  - At `ckpt-0060000`: norm 22.1 and |a| 0.0095 pass, but the spread of 4.2e-6 rad **fails**, so the actor is alive but constant.
  - At `ckpt-0150000`: norm 32.1, |a| 0.0089 and spread 0.0022 **all pass**.
  - `ckpt-0300000` does not exist, because the run died.
  - So actor L2 explains why the actor's weights collapsed in runs 1 and 2. That is the §7 hypothesis, and it is supported. But the outcome §7 called "alive but ignores its input" also appeared, at 60k.
- **At `ckpt-0160083`:**
  - Joints 1, 4, 5 and 6 output the same bound value (+, +, +, −) on all 10 cases.
  - Swapping the target error between cases changes the action by 2.0e-3 rad on average, and swapping q by 8.1e-4.
  - **Reversing the target error leaves the action with cosine 0.85 to the original.** A policy that read the target direction would roughly reverse its move.
  - Cosine with the joint direction that reduces the error is 0.11.
  - The target-error inputs are about 0.05 m in size, against about 0.8 rad for the joint angles. The network has no input normalisation (`rlTD3Agent` defaults).
  - The previous-increment and index/dwell/time inputs are identical at every start, so the swap check says nothing about them.
- The critic's Q(s, 0) falls to −13 by 150k, against −3.1 in run 2. Its action slope is 0.19–0.21 at the bound's scale, against at most 6e-6 in run 2, so the critic is no longer flat.

**Frozen seed-201 evaluation of `ckpt-0160083`** (`td3_evaluate`, `output/td3-eval-20261212-144122-614`, 129 s). It ran against the same 10 cases as runs 1 and 2; seed 301 was not used.

| Case | Run 1 (policy, 300k) end, final error m | Run 2 (policy, 300k) end, final error m | Run 3 (ckpt-0160083) end, final error m, time s |
|---|---|---|---|
| 201-001 | timeout, 0.1057 | timeout, 0.1048 | self_collision, 0.3216, 5.50 |
| 201-002 | timeout, 0.0851 | timeout, 0.0830 | self_collision, 0.3113, 5.45 |
| 201-003 | timeout, 0.1335 | timeout, 0.1380 | self_collision, 0.2766, 5.80 |
| 201-004 | timeout, 0.1304 | timeout, 0.1293 | self_collision, 0.3687, 5.50 |
| 201-005 | timeout, 0.0913 | timeout, 0.0926 | self_collision, 0.2923, 5.65 |
| 201-006 | timeout, 0.1436 | timeout, 0.1366 | self_collision, 0.4120, 5.55 |
| 201-007 | timeout, 0.0614 | timeout, 0.0675 | self_collision, 0.2525, 5.60 |
| 201-008 | timeout, 0.1084 | timeout, 0.1096 | self_collision, 0.2976, 5.50 |
| 201-009 | timeout, 0.0769 | timeout, 0.0815 | self_collision, 0.2416, 5.70 |
| 201-010 | timeout, 0.0715 | timeout, 0.0752 | self_collision, 0.2585, 5.70 |

Notes on the table:
- Every case has 0 waypoints and 0 successes in all three runs.
- Run 3's mean |increment| is 0.0098 rad, against 1.4e-5 for run 1 and 5.3e-6 for run 2.
- Run 3's final error is also its maximum in every case, so it moves away from the first waypoint and does not come back.

**Against the §7 reading:**
1. Mechanism: partly met; see above.
2. Fix: met only to the letter. Stage 2 reached 5 waypoints, which meets "at least one". Stage 3 reached none in its 128 episodes, and all 5 stage-2 waypoint episodes still crashed.
3. Frozen evaluation:
   - successes 0/10, the same as both baselines;
   - timeouts 0/10, but these are safety terminations, which is worse;
   - waypoints 0;
   - self-collisions **10/10, against 0/10**, which is worse;
   - median final error **0.295 m, against 0.0985 and 0.0987 m**, which is worse.
4. Ranking: training waypoints 147 by step 165k (run 2: 66 over 300k). Stage-3 median min-error 0.103 m (run 2: 0.096 m).

**Reading:** removing actor L2 turned a dead, still policy into a live open-loop sweep. It is about the same full-speed motion whatever the target, and it ends in the same wrist fold after about 112 steps. Stage 1 rewards that sweep, because its single case puts the first waypoint on the sweep's path. The stage-1 waypoints therefore come from memorising one motion, not from reaching. This answers §7's open question about generalising from the single stage-1 case: the actor learned the case, not the task.

**Recommended next change, TD3-only: normalise the actor's and critics' observation inputs.**
- **The change:** a fixed per-input scale on the 20 observations, so that the target error (about 0.05 m) and the previous increment (at most 0.01 rad) reach the network at a size comparable to the joint angles. For example, divide them by 0.1 m and 0.01 rad, inside the TD3 networks.
- **Why this one:** the strongest measured fact is that the actor barely reads the target error: reversing it changes the action by only a cosine of 0.85.
- **Labelling:** this is TD3-only. The environment's observations, the reward and SAC stay as they are. It needs a TD3 network builder under `src/td3/` instead of the shared `makeTD3`, so the "same interface and hidden width as SAC" line in `makeTD3` stays true only for the hidden width. §7 listed this change as not chosen for that reason; Ahmed should confirm.
- **What it does not address:** the stage-1 single case still rewards one memorised motion. If normalisation does not make the actor follow the target, the next lever is the curriculum. That is env/curriculum, shared with SAC, and Ahmed's call.
- **No safety check is changed or proposed.**

## 9. Run 4: five TD3-only changes tested as one bundle (written 12 Dec 2026, about 16:30; before any run 4; pre-registered)

**Approval.** Ahmed approved the §8 recommendation at 15:12 ("Yes, prep run 4") and widened it at 15:30: "yes put all five in run 4 if theyre good to do" (both via Helios). All five are in run 4; none was left out (see "Checked and not changed" below).

**Run 4 tests the five changes as one bundle.** They change together, against run 3, in one run. A better or worse result belongs to the bundle; it does not say which change caused it. Attributing it would need ablation runs, and none is planned here.

Evidence for this section is in `docs/td3/evidence/run4-prereg/`:
- `target-reading-baseline.log` and `run3-target-reading-baseline.csv`: the extended `td3_actor_probe` on run 3's `ckpt-0060000`, `ckpt-0150000` and `ckpt-0160083` (the baseline).
- `fresh-target-reading.csv`: the same probe on the untrained default agent and on the untrained run 4 agent.
- `run4-launch-dryrun.log`: the dry run of the exact run 4 launch file.

**Where the changes live.** Everything is in `src/td3` and `scripts/td3`. The shared env (`src/env`), `projectConfig`, the reward code, SAC, `makeTD3`, IK and every safety check are untouched.
- `spec.variant` (`src/td3/td3Variant.m`) holds the five switches. Left empty, as in runs 1–3, every switch is off: `td3_train` builds `makeTD3` itself, keeps the ±0.01 rad action spec, makes no extra random draws and evaluates with the shared `frozenController`. Runs 1–3 therefore train and evaluate exactly as before.
- `td3_train` applies the variant in its own `rlFunctionEnv` wrapper (its `reset` and `step` around the shared `taskReset` and `taskStep`).
- `td3_evaluate` reads the run's `spec.variant` from `run.json` and uses `td3Controller`, so the frozen policy sees what it saw in training.
- `td3Continuation` refuses to continue a checkpoint under a different variant, because its buffer holds other action and observation units. This is stricter than before, not looser.
- `run.json` gains a `variant` record: the settings, the 20-entry scale table and the noise in rad. `episodes.csv` gains a last column, `StartWaypoint`.

**The five changes**

1. **Stage-1 case pool.** Stage 1 draws a new route every episode from 1,000 cases of training seed 31, instead of repeating case `31-001`.
   - Built as `sampleCases(model,cfg,31,1000,2)` through the `td3Cases` cache. `sampleCases` uses the same stage-1 geometry for stages 1 and 2 (segments 0.045–0.105 m, route spread ×1). Its only stage-1 special case is repeating one case, and the pool skips that. Case 1 of the pool equals `31-001`, which the dry run checks.
   - Each episode draws a case with `randi`, the same code path stages 2 and 3 already use. Stages 2 and 3 keep their 50 cases each.
   - Why: §8 found that the actor learned stage 1's one case, not the task.
   - Why 1,000: run 3 ran 523 stage-1 episodes, and short episodes (change 4) add more. With 1,000 cases most stage-1 episodes see a route not seen before.
   - Seeds 201 and 301 are never used. The dry run built the pool in 689 s (11.5 min) and cached it in `output/td3-cache`, so the worker does not spend that time.
   - "Nearby targets, as SAC does": Abdullah's SAC trainer is not in this repo, and the shared `train_agent` also repeats the one stage-1 case. "Nearby" here means stage-1 segment lengths. This is my reading; Helios or Abdullah should confirm that it matches the SAC method.

2. **Normalised actions.** The agent acts in −1…+1. The wrapper multiplies by `cfg.maxIncrement` (0.01 rad) before `taskStep`, which still clips at ±0.01 rad as before.
   - The exploration and smoothing overrides are in agent units, so they are ×100. The noise in rad is unchanged, and the dry run asserts it:

     | Override | Run 3 (rad) | Run 4 (agent units) | Run 4 in rad |
     |---|---:|---:|---:|
     | ExplorationStd | 0.003 | 0.3 | 0.003 |
     | ExplorationStdMin | 0.001 | 0.1 | 0.001 |
     | ExplorationStdDecay | 1e-5 | 1e-5 (a rate, no unit) | – |
     | TargetSmoothStd | 0.002 | 0.2 | 0.002 |
     | TargetSmoothStdMin | 0.002 | 0.2 | 0.002 |
     | TargetSmoothLimit | 0.005 | 0.5 | 0.005 |

   - Why: in §7 the ±0.01 output scaling multiplies the actor's Jacobian by 0.01. With ±1 actions the actor ends in its `tanh`, and the critic's action input is of order 1, like the scaled observations.

3. **Fixed input scale.** One `scalingLayer` (`obsScale`, obs ./ scale, no learnable parameters) sits between the observation input and the first layer of the actor and of both critics (`src/td3/td3MakeAgent.m`).
   - The agent is first built by `makeTD3` under seed 401, at the same width 128, with the same layout and the same initial weights, and the layer is then inserted. A check in MATLAB gave the new actor on obs exactly the output of the `makeTD3` actor on obs ./ scale (difference 0), and the same for critic 1.
   - The critics' action input is not scaled: under change 2 it is already −1…+1.
   - Every constant comes from the observation's definition (`taskObservation`, `pandaModel`, `projectConfig`). None is estimated from data or from seeds 201 or 301. `src/td3/td3ObservationScale.m` holds the vector with its reasons:

     | Inputs | Scale | Reason |
     |---|---|---|
     | 1–7 joint angles q1…q7 | 2.8973, 1.7628, 2.8973, 3.0718, 2.8973, 3.7525, 2.8973 rad | each joint's largest \|limit\| in `pandaModel`, so each stays in −1…+1 |
     | 8–10 target error x, y, z | 0.1 m each | the order of one waypoint segment (0.045–0.105 m in stages 1–2; 0.060–0.165 m, then ×1.45, in stage 3) |
     | 11 active waypoint | 4 | the number of waypoints, so 0.25–1 |
     | 12 dwell fraction | 1 | already 0–1 (dwell steps / `cfg.holdSteps`) |
     | 13 time remaining | 1 | already 0–1 (1 − steps / `cfg.maxSteps`) |
     | 14–20 previous applied increment | 0.01 rad each | `cfg.maxIncrement`, so each stays in −1…+1 |

   - Why: §8 measured that the actor barely reads the target error, which reaches it at about 0.05 m against about 0.8 rad for the joint angles.

4. **Easier 1- and 2-waypoint training episodes**, in all three stages: 20% of training episodes start at waypoint 4 (one waypoint left), 20% at waypoint 3 (two left), and 60% run the full route.
   - The start pose is the case's own witness pose at the previous target (`witness(:,k)`). `taskReset` has already checked the whole witness route safe, and `td3StartAt` checks the pose again.
   - The counters start at zero, so `Waypoints` counts only the waypoints reached in that episode. The 400-step timeout and every reward term are unchanged. One `rand` per episode picks the start; this draw happens only under this variant.
   - `StartWaypoint` in `episodes.csv` records each episode's start, and the traces' `ActiveWaypoint` column shows it too.
   - Why: in run 3 every stage-1 waypoint episode ended in the wrist fold, so waypoints 3 and 4, holding and the success reward were almost never experienced. Short episodes give them directly.
   - Why this mix: the scored task is the full route, so it stays the majority. Equal, round shares for one and two waypoints. None of it was tuned on seed 201.

5. **Time-remaining input clamped at ≥ 0.75** (`td3Observe`): the agent sees observation 13 as max(value, 0.75), in training, in evaluation (`td3Controller`) and in the probe alike.
   - The real timeout stays at 400 steps, with its penalty unchanged.
   - The input still falls from 1 to 0.75 over the first 100 steps, then stays at 0.75. Why: a short episode starts with the time input at 1, while a full route reaches the same waypoint later. Past step 100 the clamp makes those two situations look the same to the agent.

**The scored test is unchanged:** frozen, greedy evaluation on the 10 seed-201 cases (`sampleCases(...,201,10,3)`), starting at waypoint 1, on the 4-waypoint task, through the shared `evaluateCases` and `rolloutCase`. Seed 301 is not used.

**Everything else is exactly run 3:** actor L2 0, critic L2 at its default, learning rates 3e-4, buffer 1e6, warm start 2000, the v2 reward weights (progressPerMetre 50, waypoint 10), a 300k budget, stage shares, checkpoints every 10k, traces every 20, monitor off, a fresh start, seeds 31/32/33 and agent seed 401. The launch file asserts it.

**Launch file: `scripts/td3/td3_run4_launch.m`, the exact file to run.**
- It loads run 3's `spec.mat`, sets the variant and the ×100 noise, and asserts that the spec equals run 3's in every other field.
- It also asserts the rad noise, the seeds (no 201 or 301), the stage-1 pool, the short-episode start and the `obsScale` layer in all three networks, then runs `td3_preflight` (now with a Variant row).
- **Unlike run 3's file, it defaults to a dry run.** Launching needs `dryRun = false; run('.../td3_run4_launch.m')`; it then calls `td3_launch`, so the worker is detached.
- The dry run passed every check: 1,000 distinct cases, case 1 = `31-001`, segments within 0.045–0.105 m; starts at waypoints 3 and 4 with the counter at 0; `obsScale` in all three networks; noise 0.003 / 0.002 / 0.005 rad; all 15 preflight rows pass; it ended "DRY RUN: not launched" (`run4-launch-dryrun.log`).
- The launch waits for Nyx's preflight GO and Helios's push.

**Wiring smoke, not run 4** (`run4-wiring-smoke.log`): a 600-step smoke run (`td3RunSpec("smoke")`, so default noise, not run 4's spec) with run 4's five switches. It trained, evaluated and probed without error.
- `run.json` carries the variant record with a 0.01 rad action unit.
- `episodes.csv` ends in `StartWaypoint`; both stage-3 episodes started at waypoint 4.
- `td3_evaluate` and `td3_actor_probe` read the variant from `run.json`.
- The probe on its first checkpoint equals the fresh run 4 agent above.
- Its scores mean nothing and are not results.

`checkcode` is clean on all 15 changed files. `checkTD3RunRecords` and `td3_gui_selfcheck(pwd,false)` pass.

**Checked and not changed:**
- `td3_run3_launch.m` now compares against run 2's revalidated spec, because specs carry a `variant` field. Run 3's behaviour does not change.
- No reward weight, safety check, seed or shared file changes. No safety check is changed or proposed.

**Target-reading probe.** `td3_actor_probe` gains four columns, on the same 10 seed-201 start observations, frozen and noise-free:
- `CosReverse`: the mean over the 10 pairs of the cosine between a(s) and a(s with the target error, obs 8–10, negated);
- `ReverseNonPositive`: how many of the 10 pairs are valid and have that cosine ≤ 0;
- `DownhillPositive`: how many have `CosDownhill` > 0;
- `ReverseInvalid`: how many of the 10 pairs are invalid.

**Validity rule for reversal pairs** (added after Nyx's run 4 preflight finding F1, before launch; `src/td3/td3ReversalScore.m`).
- **Why:** stopping is not reversing. At 660497e an actor that moved on the 10 start observations but output zero on every reversed one scored `CosReverse` 0 and 10/10, and could read "fixed".
- **What makes a pair valid:** both a(s) and a(reversed s) are finite, and each has mean |a| over the 7 joints of at least **0.001 rad**, the §7 activity floor.
- **How an invalid pair is scored:**
  - it scores cosine **+1**, the "ignores the target" value, so it can only raise the mean, never lower it;
  - it never counts towards `ReverseNonPositive`;
  - the denominator stays 10, and `ReverseInvalid` reports how many pairs were invalid.
- **Downhill needs no floor:** a zero action already scores `CosDownhill` 0, which does not count as > 0 and cannot lift the mean towards 0.3.
- **Proof on the zero-action counterexample** (`tests/td3/checkTD3ReversalFloor.m`, log `f1-reversal-floor-check.log`):
  - run 3's `ckpt-0160083` actions on the originals with zero reversed actions: the old scoring gives 0.000 and 10/10, so (b) passes; the new scoring gives +1.000, 0/10 and 10 invalid, so (b) fails;
  - reversed actions of 1e-5 rad, 9.9e-4 rad, NaN or Inf fail the same way;
  - five true reversals plus five stops: the old scoring gives −0.50 and 10/10 (pass); the new gives 0.00, 5/10 and 5 invalid (fail);
  - controls behave as expected: R = −A passes with −1 and 10/10; R = A fails with +1 and 0/10; a reversal of exactly 0.001 rad counts as valid.

Under a variant the actor sees `td3Observe(obs)` and its output is converted to rad, so every column stays in rad. At run 3's `ckpt-0150000` the old columns match the earlier probe to 4e-14. With the validity rule:
- every run 3 baseline pair and every fresh-default pair is valid, so their numbers are unchanged;
- the untrained run 4 agent has 3 of 10 pairs below the floor, which moves its `CosReverse` from 0.79 to 0.84.

**Baseline** (`run3-target-reading-baseline.csv`, `fresh-target-reading.csv`):

| Agent | Actor norm | Mean \|a\| (rad) | Spread (rad) | CosDownhill | Downhill > 0 | CosReverse | Reverse ≤ 0 | Invalid pairs |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Fresh default (±0.01 rad) | 13.34 | 0.0027 | 1.1e-4 | −0.10 | 5/10 | 1.00 | 0/10 | 0 |
| Fresh run 4 agent | 13.34 | 0.0013 | 4.9e-4 | −0.03 | 4/10 | 0.84 | 0/10 | 3 |
| Run 3 `ckpt-0060000` | 22.10 | 0.0095 | 4.2e-6 | 0.03 | 6/10 | 1.00 | 0/10 | 0 |
| Run 3 `ckpt-0150000` | 32.14 | 0.0089 | 0.0022 | 0.06 | 5/10 | 0.78 | 0/10 | 0 |
| Run 3 `ckpt-0160083` | 33.31 | 0.0090 | 0.0022 | 0.11 | 5/10 | 0.84 | 0/10 | 0 |

**Pre-registered reading** (run 4 against run 3)
1. **Target-reading checks** at `ckpt-0060000`, `ckpt-0150000` and `ckpt-0300000` (the three stage ends), with `td3_actor_probe`:
   - (a) **Activity, as in §7:** actor norm above 1, greedy mean |a| at least 0.001 rad, and spread at least 1e-4 rad.
   - (b) **Reversal:** mean `CosReverse` ≤ 0, and `ReverseNonPositive` at least 8/10, both under the validity rule above (an invalid pair scores +1 and is not counted as ≤ 0). A policy that reads the target turns its move round when the error is reversed (−1 if it reads nothing else); one that ignores the target keeps its move (+1); one that stops on the reversed observation is invalid. Run 3: 0.84, 0/10, no invalid pairs.
   - (c) **Downhill:** mean `CosDownhill` at least 0.3, and `DownhillPositive` at least 8/10. "> 0" alone would not separate run 4 from run 3, which already had 0.11 and 5/10.

   **These thresholds are pre-registered diagnostic heuristics, not calibrated significance tests.** Two illustrative null calculations, valid only under assumptions that are not established for 10 fixed robot observations and one shared deterministic policy:
   - if the 10 action directions were independent and isotropic in 7 joints, the mean cosine would have a standard error of about 0.12 (1/√7/√10), putting 0.3 about 2.5 standard errors above 0;
   - if the 10 signs were independent fair coin flips, 8 or more positive would have probability 0.0547.

   So the checks support at most a bounded claim about target sensitivity on these 10 tuning cases, including the synthetic error reversals. **The task evidence is the full-route rollouts in point 2.**

   Verdict per checkpoint:
   - **Fixed:** (a), (b) and (c) all pass.
   - **Partly fixed:** (a) passes and only one of (b), (c) passes; or neither passes but mean `CosReverse` is below 0.5, a clear drop from run 3's 0.84.
   - **Not fixed:** anything else, including any checkpoint where (a) fails.

   The verdict at 300k is the target-reading result. The verdicts at 60k and 150k show its course.
2. **Main result: the frozen 10-case full-route evaluation** (`td3_evaluate` on run 4's `policy.mat` at 300k), against run 3's `ckpt-0160083` (0/10 successes, 0 waypoints, 10/10 self-collisions, median final error 0.295 m) and runs 1 and 2 (0/10, 10/10 timeouts, 0.0985 and 0.0987 m). Measures are reported separately:
   - successes;
   - waypoints reached;
   - joint-limit and self-collision terminations;
   - timeouts;
   - median final error.

   The order is: more successes, then more waypoints, then fewer safety terminations, then a lower median final error. `ckpt-0060000` and `ckpt-0150000` are evaluated on the same cases as a secondary trend. If run 4 stops before 300k, its last checkpoint is evaluated and labelled as such.
3. **Training telemetry (secondary):** waypoints and safety terminations per stage, split by `StartWaypoint`.

**Possible outcomes:**
- Target reading fixed and the evaluation reaching waypoints: the bundle works. Which change matters would need ablations, which are Ahmed's call.
- Target reading fixed but no evaluation waypoints: the actor reads the target but does not get there in time or safely. Report the terminations; no safety check is changed.
- Not fixed or only partly fixed: the TD3-side levers in this bundle are used up. **The next lever is the shared curriculum**, which is Ahmed's call because it is shared with SAC: the stage design in `sampleCases` and the stage shares used by both methods, and the shared reward.

**Note for the GUI** (now Hephaestus's): specs carry a `variant` field, `run.json` a `variant` record, `eval.json` a `variant` text, and `episodes.csv` a `StartWaypoint` column.

## 10. Run 5: soft joint-limit barrier (12 Dec 2026)

**Why.** Run 4 (`td3-dev-20261212-165606-802`) was stopped at 29,720 steps. From 20k steps every episode ended at a joint limit (last 30: 30 of 30). Every sampled failure folded joint 4 (elbow, to its −3.07 rad stop) or joint 5 into its stop, usually after reaching within 1–3 cm of the target. The hard limit only punished the crash (−12 once), so nothing taught the arm to back off before it.

**Change (TD3-only, one variable).** Run 5 = run 4 + `variant.limitBarrier = [0.5 0.3]`: the training reward subtracts `td3LimitBarrier(q)` = 0.5·Σ(1 − d/0.3)² over joints within 0.3 rad of a stop (d = distance to the nearer stop), 0 elsewhere. Zero on all 1000 stage-1 start poses and all short-episode witness starts. The shared env, reward weights, safety check and evaluation are unchanged; `episodes.csv` keeps the shared env return and `barrier.csv` holds the per-episode penalty (columns Episode, GlobalStep, Barrier; run 5's own file has no header row, runs after it start with one). Ahmed: "fix it" (~17:30).

**Read at 60k.** Joint-limit share of the last 20 episodes falls below 50% and mean waypoints rise above run 4's 10–15k level (0.35). If joint limits only turn into timeouts at the stop, the next lever is locking joint 7 or a posture term, not a bigger barrier.

**Result (written 13 Dec 2026).** The 60k read passed (18:35): episodes 163–182 had 0 joint-limit endings and 0.8 waypoints on average. Joint-limit endings stopped after about 20k steps (44 in the whole run). The last 20 training episodes reached 20/20 successes by about 125k steps and stayed at 19–20/20. Ahmed chose to stop at 200k so the test and the app check could come first. The run stopped at **200,360 steps** (stages 60,000 / 90,000 / 50,360 of 150,000) at `ckpt-0200360`; it has no `policy.mat`. The name keeps `300k`, its configured budget, not what it ran.

The frozen greedy evaluation `td3-eval-20261213-000840-789` uses the 10 seed-201 tuning cases. Their case matrices are byte-identical to run 3's evaluation, which scored 0/10. Run 5 scored **10/10 successes, 40/40 waypoints, 0 joint-limit, 0 self-collision, median final error 0.011934 m**. The only TD3 code change since launch is the `barrier.csv` header row (`eca8d41`), so `td3CodeChanged` is true.

Nyx reviewed it as SOUND (`docs/td3/review/nyx-20261213-run5-final.md`). Any write-up must state:
- the budget actually run (200,360 steps, last stage partial);
- that rewards are the TD3-only 50/10 weights, and that the learner also subtracted the barrier (curves in `episodes.csv` show the env return before the barrier);
- that this is a seed-201 tuning result, not an unseen test or a matched SAC comparison;
- that several changes separate it from run 3, so the gain is not the barrier's alone.

## 11. Run 5 to 300k, and run 6: smoother motion (13–14 Dec 2026)

**Run 5 finished.** Ahmed chose to finish run 5 to the common budget (13 Dec, ~03:50). `td3-dev-20261213-035345-755` resumed from `ckpt-0200360`, replay buffer included, with run 5's own spec, and completed at 300,000 steps. The resume restarts inside stage 3, so it is not bit-identical to an uninterrupted run. Frozen results: seed 201, 10/10, median final error 7.5 mm; seed 1201, 1,000/1,000, median 9.1 mm; 0 violations in both.

**Why run 6.** Run 5's motion was jerky. In every evaluated route some joint was driven to the full ±0.01 rad bound, and its smoothness C (sum over steps and joints of the squared change in applied increment, `SquaredActionChangeRad2` in `rolloutCase.m`) was 7.9 ×10⁻³ rad² per route. Ahmed asked for "a run with fixed noisy motion and make it smoother" and "prep the new run to be smoother and faster" (13 Dec evening), and for routes longer than four waypoints.

**Change (TD3-only, three variables together, so not attributable one by one).**
- `variant.actionFilter = 0.3`: the applied request is 0.3 × new + 0.7 × previous applied increment (`td3FilterAction`), before the shared clip and safety check. It runs in training and in the frozen controller (`td3Controller`).
- `variant.hideIndex = true`: observation 11 (waypoint number) always reads 1 (`td3Observe`), so the interface accepts a route of any length (app Waypoints tab, 1–12 points); reliability is shown only for the tested route lengths.
- `LearningFrequency 100`, `MaxMiniBatchPerEpoch 60`: 60 learning calls every 100 steps instead of one per step.
Everything else is run 5's spec, checked by `td3_run6_launch.m`.

**Result.** Run 6 ended stage 1 above run 5 and stage 2 below it (last-50 success 26 % / 68 % against 18 % / 94 %; filtering and fewer learning calls were not separated; stage 2 swings between about 10 % and 100 %), then settled in stage 3 (1,370 of 1,423 successes; 96 % in the last 50). Frozen: seed 201, 10/10, median final error 9.0 mm, C 0.97 ×10⁻³ rad² (about 8× smoother than run 5), mean simulated time 5.0 s (run 5: 4.3 s). Seed 1201: 995/1,000 (3,995/4,000 waypoints); the 5 failures are self-collisions after waypoint 3, 0 joint-limit; median final error 0.0116 m; C 0.99 ×10⁻³ rad² (run 5: 7.81); largest increment reaches the 0.01 rad bound in 5 routes.

**Selection for Progress 3.** Run 6, for smoothness, at a cost of about 2.5 mm in final error, 0.7–0.9 s per route and 5 self-collisions in the 1,000 seed-1201 routes (run 5: none). Both choices used seed 201 and seed 1201, so neither is an unseen test; seed 301 stays reserved for Progress 4.
