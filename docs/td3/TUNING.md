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
