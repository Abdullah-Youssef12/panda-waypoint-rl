SOUND — the saved evidence supports run 5's frozen, greedy **10/10 tuning-case successes, 40/40 waypoints, zero joint-limit or self-collision terminations, and median final error 0.011934 m**, at checkpoint `ckpt-0200360` after **200,360 training steps**. This verdict covers that development result; it does not certify a completed 300k run, unseen final evaluation, or a fair TD3-versus-SAC comparison.

# Run 5 final evidence review — Nyx, 13 December 2026

Read-only review, except this note. No MATLAB, training, evaluation, git writes, or changes to output files. Source references below are pinned to `eca8d41`, compared with launch commit `1cc2698`; the archived launch source was also checked. Evidence shorthand:

- **R** = `output/td3-dev-20261212-172907-282/`
- **E** = `output/td3-eval-20261213-000840-789/`
- **E3** = `output/td3-eval-20261212-144122-614/`

## Findings and submission limits, ranked

**No blocker found in the claimed result or the code-change explanation.** The following disclosures matter for grading.

1. **Should-fix in submission wording: disclose the actual budget and partial last stage.** `R/state.json:6–20`, `R/events.csv:28–30`, and `R/checkpoints/ckpt-0200360/checkpoint.json:2–9` agree: a requested stop at 200,360 steps, with stage consumption **60,000 / 90,000 / 50,360**, rather than the planned 60,000 / 90,000 / 150,000. The run name still contains `300k`; that is its configured budget, not its achieved length. Do not describe it as a finished 300k experiment or silently equate it to run 3's 160,083-step checkpoint. State both stopping points. The course's common-budget requirement remains a separate issue; this review does not establish an instructor-approved replacement budget.

2. **Should-fix in reward/curve captions: disclose both reward changes.** `R/run.json:250–264` records progress/waypoint weights **50/10**, versus shared defaults **20/4**. In addition, `scripts/td3/td3_train.m:296–311` subtracts the TD3-only joint-limit barrier from the learner's reward. `episodes.csv` and traces retain the environment return under the **overridden 50/10 weights**, before the barrier; the learner's episode return is `Return - Barrier`. Calling these curves “the shared reward” without that distinction would mislead. `R/barrier.csv` has **no header**: all 1,436 rows are data and join the episode/global-step keys. Do not discard its first row when plotting. Evaluation return also uses 50/10, with no barrier deduction (`scripts/td3/td3_evaluate.m:25–28`; `src/evaluation/rolloutCase.m:11–12`). Success, waypoint and violation counts remain task outcomes, independent of that return accounting. A same-reward, same-budget comparison with SAC has not been established here.

3. **Should-fix in claims/ledger: call this a tuning result and record the stopped trial.** `E/eval.json:7–9` says seed 201, ten cases, greedy. The same cases have informed earlier diagnostics and run selection; 10/10 is not an unseen-test success-rate estimate or a guarantee of zero future violations. `docs/td3/TUNING.md:472–478` currently ends with run 5's proposal and 60k reading rule; carry the observed outcome and early stop into the trial record used for submission, retaining failed runs. Improvement over run 3 is supported on these cases, but several intervening changes and unequal training lengths prevent attributing it solely to the barrier.

The course distinction is explicit: **Progress Robotics.pdf, page 1** asks Progress 3 for a frozen ten-case **tuning-seed** test, stage learning curves, settings and failure/change evidence. Its page 2 and **Selected Topics in Robotics Project.pdf, pages 2–3** require common reward/budget/seeds for method comparisons and a later thirty-case unseen evaluation. Sources: `D:/Projects/Project Descriptions/`. Seed 201 is therefore appropriate for this Progress 3 evidence; reserve seed 301 for the final protocol. The course also permits progressively simplified training conditions, but those conditions must be disclosed.

## Evaluation: numbers and per-case support

`E/eval.json:3–6` names the stopped checkpoint. Lines 22–26 contain the claimed totals. Independently summing `E/episodes.csv:2–11` reproduces **10 successes, 40 waypoints, zero joint limits, zero collisions** and median final error **0.0119339769921729 m**. Every row terminates with `success`.

| Seed-201 case | Steps | Final error (mm) |
|---|---:|---:|
| 001 | 96 | 14.983 |
| 002 | 101 | 14.147 |
| 003 | 81 | 11.853 |
| 004 | 101 | 7.873 |
| 005 | 88 | 9.201 |
| 006 | 84 | 9.845 |
| 007 | 75 | 13.050 |
| 008 | 87 | 12.015 |
| 009 | 75 | 11.560 |
| 010 | 88 | 15.374 |

I checked **all ten** `E/TD3-201-001.csv` through `TD3-201-010.csv`, not a selected example. Each trace starts at waypoint 1, records four ordered waypoint events, has ten consecutive hold intervals at each completed waypoint within the 0.02 m tolerance, and ends with `Completed=4`, a success event and `Done=1`. Steps are contiguous, no earlier row is terminal, reward sums and final errors agree with the corresponding episode row, and simulated time equals steps × 0.05 s. Applied increments stay within ±0.01 rad. These checks use the recorded traces and task code; I did not rerun collision geometry or execute the checkpoint.

`E/worker.log:4–15` agrees with the aggregate success, waypoint and violation counts. Its `FinalErrorM` is a **mean**, approximately **0.011990 m**, with sample SD **0.0024883 m**; it is not the median. Both agree with the CSV calculations and `summary.csv`. The 0.0119 m claim is a valid rounded median, not a transcription of the log's mean.

## Frozen policy, seed and unchanged task

`scripts/td3/td3_evaluate.m:30–47` takes `cfg.tuningSeed`, rejects equality with the reserved evaluation seed, samples ten stage-3 cases, and calls the shared evaluator. `R/run.json:136–144` records training seeds 31/32/33, tuning seed 201 and final seed 301. No final-seed use was found in this evaluation path or its evidence.

`src/td3/td3Controller.m:8–16` obtains a greedy policy and calls only `getAction`, with the trained observation transform and conversion back to radians. The evaluation path contains no learning calls or exploration noise. The stage-1 pool and short-episode reset are training wrappers; shared `rolloutCase.m:5–16` resets and runs the ordinary full route. All ten traces independently confirm this. Observation scaling and the time-input floor remain policy preprocessing, as specified; they do not alter the real 400-step timeout, dwell, tolerance or safety checks.

For a stronger comparison than matching IDs, I decompressed the saved MATLAB-v5 variables in **E/cases.mat** and **E3/cases.mat**. The serialized `cases` matrices are byte-identical (SHA-256 `8af51423ef7e0d281b80dd42061ac88078f8a32d78eaedc862454c59427e3252`); the saved `cfg` matrices also match. E3's ten CSV rows reproduce **0/10 successes, 0 waypoints and 10 self-collisions**, at `ckpt-0160083`, against run 5's 10/10 on the same physical cases. This is a valid within-TD3 development comparison with the qualifications above.

## `td3CodeChanged=true`: fully explained, no policy change

The exact `git diff 1cc2698..eca8d41 -- src scripts` contains only `scripts/td3/td3_train.m:334–336`: name `barrierFile`, write `Episode,GlobalStep,Barrier` if that file does not exist, then append the same penalty row as before. This executes in episode logging after reward construction; it changes no transition, reward, network, action, case, optimizer or evaluation code. Run 5 already has a barrier file, so even the added header branch would be skipped for that existing file.

I checked all **50** files in R's recorded source snapshot: every normalized content hash matches its manifest and every archived file matches `1cc2698`. Comparing that same file set with `eca8d41` changes only the logger above. Rebuilding the snapshot digest in the recorded order reproduces **both exact digests** in `E/eval.json:31–32`:

- Launch: `7d8f14bc0b93cd49eed09f8a7894e9ddaae1f19bba1e476ad3cf40c87550fa01`
- Evaluation: `b4e6c32df235a2aee6ac8b83ec0a0b2d1cf0b5b3b60e68b5da26c5a0dd8165c5`

Thus the flag at line 33 is correctly conservative and completely accounted for. The launch's `gitDirty=true` (`R/run.json:484–485`) is explained by archived `source/git-status.txt:1`, an untracked GUI handoff directory; archived `uncommitted.diff` is empty. There is no unexplained source difference in the policy path. The shared config/source identity also matches (`E/eval.json:27–30`). The diff changes no shared environment, reward implementation, SAC, IK or safety check. Shared `taskStep.m:6–10,29–32` still validates, clips and rejects unsafe candidate motion, and `projectConfig.m:8–12` retains 0.02 m tolerance, ten hold steps and ±0.01 rad limits.

## Training history: improvement, with early failures retained

All **1,436** episode rows were included. Global-step differences match episode lengths and sum to **200,360**. The following bins use the **episode-ending** global step, `(lower, upper]`, and include full and shortened training episodes. Columns are termination counts, not cumulative totals.

| Ending-step bin | Episodes | Success | Joint limit | Collision | Timeout | Truncated | CSV lines |
|---|---:|---:|---:|---:|---:|---:|---|
| 0–20k | 62 | 2 | 23 | 9 | 28 | 0 | R/episodes.csv:2–63 |
| 20–40k | 60 | 11 | 4 | 14 | 31 | 0 | R/episodes.csv:64–123 |
| 40–60k | 58 | 11 | 0 | 4 | 42 | 1 | R/episodes.csv:124–181 |
| 60–100k | 190 | 122 | 12 | 13 | 43 | 0 | R/episodes.csv:182–371 |
| 100–150k | 368 | 287 | 1 | 33 | 46 | 1 | R/episodes.csv:372–739 |
| 150–180k | 412 | 406 | 4 | 0 | 2 | 0 | R/episodes.csv:740–1151 |
| 180–200,360 | 286 | 283 | 0 | 2 | 0 | 1 | R/episodes.csv:1152–1437 |

This contradicts any claim that every episode after 20k still ended at a joint limit in **run 5**. It also prevents claiming safety failures disappeared immediately: joint-limit endings recur in stage 2 and early stage 3. At 60k, the final twenty rows have **zero joint limits and mean waypoints 0.8**, satisfying the preregistered `TUNING.md:478` thresholds, but **13 timeouts**, so that early check alone was not proof of task mastery.

Short episodes inflate aggregate success relative to a full-route metric. Filtering stage 3 by `StartWaypoint=1` gives **401 successes / 405 full-route training episodes** (one joint limit, two collisions, one timeout). This is strong training progress, still on the training pool. The final twenty mixed-length episodes contain 19 successes and one administrative truncation, matching `R/state.json:27–35`; the stopped last episode is not a task failure. The separate frozen full-route test supplies the claimed task evidence.

Suggested submission sentence: **“Run 5 was stopped at 200,360 environment steps. Its frozen greedy checkpoint completed all four ordered waypoints, including the required dwell, on all ten fixed seed-201 tuning cases, with no joint-limit or self-collision terminations and median final error 0.011934 m. Training used TD3-specific reward weights and a joint-limit barrier. The reserved thirty-case final evaluation and matched-method comparison remain separate.”**
