# Progress 2 working update

29 November 2026. Sequential-waypoint environment, imported Panda appearance and workspace/manipulability analysis. Training and final evaluation remain separate work. No commit or publication is claimed by this update.

## Environment and evidence

The task uses 20 observations, seven joint increments clipped to +/-0.01 rad, fixed 0.04 m finger coordinates and a 400-step horizon at 0.05 s per step. Ten complete intervals with both endpoints inside 2 cm complete each waypoint. A safety failure rejects the candidate and overrides every other reward. Final success takes precedence over timeout on step 400.

The tracked point is `panda_hand_tcp`, Franka's tool point between the fingertips, 0.1034 m along the `panda_hand` z axis (`cfg.toolOffset`). The collision policy excludes direct parent-child pairs and the overlapping fixed `panda_link7`/`panda_hand` assembly. Dwell and remaining time are fractions in the observation. Final success keeps active index 4 and dwell 10. The existing numerical reward weights are provisional test values. The implementation uses direct MATLAB functions and the standard `rlFunctionEnv` reset/step interface.

The native run on MATLAB R2026a Update 5 checked 20 valid resets, clipping, actual joint-limit/collision fixtures, reward and terminal edge cases, and two scripted episodes. The positive script completes all four waypoints; the interrupted hold clears dwell and times out at step 400. All 30 random-policy cases timed out: success 0%, return -8.451 +/- 0.862 (sample SD). The saved traces of the 5 December rerun are in `output/validation-20261205-133414-326/`.

## Marking checklist (5 December rerun)

`progress2_checklist` (in `scripts/running/`) reruns `validate_env` natively, then adds the checklist-specific outputs. MATLAB R2026a, 5 December 2026. Copies of its outputs and console log are in [evidence/checklist/](evidence/checklist/); the report is [Progress-2-Report.pdf](Progress-2-Report.pdf). Page numbers are the printed ones.

| # | Checklist item | Where it is shown |
|---|---|---|
| 1 | 20+ resets within joint limits, collision free, start and targets from the configured ranges | Report Table 4 (p. 8); `reset-checks.csv`, `reset-targets.csv`. 20/20 pass: minimum limit margin 0.637 rad, offset/spread at most 1.00, all 80 targets in the box |
| 2 | Over-limit action saturated, \|Δq\| ≤ 0.01 rad per joint | Report Table 5 (p. 9); `clipping-example.csv`. Requests of 0.5, -2, 1 and -0.02 rad are applied as ±0.01 rad |
| 3 | Joint-limit termination with its output | Report Tables 6-7 (pp. 9, 11), Figure 7; `failure-summary.csv`. Step 290, `joint_limit`, reward -12, isDone 1, applied Δq 0 |
| 4 | Collision termination with its output | Report Tables 6-7, Figure 8; step 148, `self_collision`, reward -12, isDone 1. The task has no external obstacle, so only self-collision applies |
| 5 | At least two sequences, each with its purpose | Report Table 6 (p. 9); `sequences.csv`. Four sequences: success, interrupted hold/timeout, joint limit, self-collision |
| 6 | Reward and isDone against step for each sequence | Report Figures 5-8 (pp. 11-13); `*-reward-isdone.png` |
| 7 | Reward and isDone behave as intended (one success, one violation) | Report pp. 11-13: isDone stays 0, then 1 at step 217 (success, reward 12.04), 400 (timeout, -4.01), 290 and 148 (violations, -12) |
| 8 | 30 random-action cases in [-1, 1], success rate and mean ± SD return | Report Table 8 (p. 13); `random-unit-summary.csv`. U[-1, 1] clipped: 0/30, -9.406 ± 1.977. Within-limit 0.01·U[-1, 1]: 0/30, -8.451 ± 0.862 |
| 9 | Seed of the 30 cases | Report p. 13: case seed 102, action-stream seed 103 |

The current validation source also includes two full safety-failure scripts from the original valid reset: steady joint-1 motion to a rejected limit step, and bounded motion toward the saved self-collision fixture. They assert the terminal reason, exclusive failure reward and unchanged accepted pose, then save CSV traces and terminal-step summaries. They ran natively on 29 November: the joint-limit demo is rejected at step 290 and the self-collision demo at step 148, each with reward -12 and the intended termination. `record_failure_demos(validationFolder)` can record only these two additions from saved inputs without repeating workspace analysis or exporting media; the replay starts paused and exposes all four terminal demos plus a random-case selector.

SAC and TD3 initialize with the shared 20/7 interface and two 128-unit ReLU hidden layers. Interface checks perform zero learning updates. The final 30-case evaluation remains reserved.

## Connection to Progress 1

Reference: *Formatted Progress_1 Report - Styled.pdf*, in the parent project folder. Section **2.5 Reward**, printed pp. **4-5** (PDF pages **5-6**), defines progress, dwell, completion, success, raw squared increment change, time cost and exclusive safety failure. Table 3 and its equations leave numerical weights to be set and tested. Section **3.3 Selected algorithms**, printed p. **8** (PDF page **9**), specifies SAC/TD3, two 128-unit ReLU layers, matched reward/seeds/cases and an initial 300,000-step budget.

Those design choices were discussed in Progress 1. That styled report does **not** fix numerical reward weights or enumerate seed values; the values now in `config/projectConfig.m` remain provisional implementation settings. This citation uses the submitted styled report, rather than the older 32-observation draft. No claim of trained performance follows from either report.

## Robot appearance and workspace

Official Franka Panda visual meshes are kept in `assets/franka_description/`, together with the source revision, hashes, xacro source and Apache-2.0 license. `pandaVisualModel` attaches them to a copy of the MATLAB reference model. Twenty seeded configurations gave identical body transforms and collision outcomes. The report uses [home](evidence/home.png), [task start](evidence/task-start.png), and the [FK table](evidence/forward-kinematics.csv). Task start is the report's nominal `qReady`.

The workspace analysis follows the point-cloud and SVD manipulability approach in the Doritos project at commit `f65422e5bdbe0684f8b37faed6419d617196c929`. Panda FK supplies positions; rows 4-6 and arm columns 1-7 of the geometric Jacobian supply `prod(svd(Jv))`. The saved 2,000-configuration sample has 1,749 safe configurations and 73 safe points inside the task box. It estimates reachability and configuration-dependent dexterity; it is not an exhaustive workspace or separate singularity study.

`workspaceSamples` is the number of randomly drawn joint configurations; `workspaceSeed` makes that draw reproducible. The analysis uses **20,000** draws with seed **464128**: 17,480 safe configurations, 771 of them inside the task box (the earlier 2,000-draw run gave 1,749 and 73). More points improve spatial coverage and reduce sampling noise but do not prove reachability everywhere.

## Run and read the code

```matlab
run_all
```

`startup` adds active source, command, test and configuration folders. `run_all` checks robot FK/safety, imported appearance, SAC/TD3 interfaces, task validation, workspace/manipulability, then shows the robot and opens an interactive saved-episode replay with status, playback controls and an optional workspace overlay. Six evidence kinds are active. The runner prints a short explanation before each step and reuses only matching intact results. It never trains or records video. Read the [output guide](../../output/README.md) for columns and calculations, and the root README for the folder map.

`src/env/` defines the environment. In particular, `taskStep.m` owns reward, dwell and termination; `taskReset.m` initializes a checked case; `taskObservation.m` exposes the 20 inputs; `makeWaypointEnv.m` wraps them for RL. Running commands, visualization, training and evidence bookkeeping have separate folders.

Simulink is **parked** under ignored `archive/simulink/` and is no longer required by the active runner. Its historical 172-sample, zero-difference replay output stays local. Reintroducing it is separate future work.

## Settings and verification

Task timing and bounds are in `config/projectConfig.m`, alongside provisional reward weights, seeds, 128-unit width, curriculum shares and the 300,000-step assessed budget. `cfg.approved` remains false. Checks and evidence reuse do not turn it on; `run_all` performs no numerical tuning.

The six active result kinds were regenerated natively on 29 November after the previous review fixes; numerical task results matched the earlier runs, with changed wall-clock timings. After the folder reorganization, the replay and the failure demos, they were regenerated natively again: all six runs match their receipts, and 19/19 validation tests pass. Current verification is recorded in the local code guide. Native batch checks do not establish that the animation looks right interactively.

Old-arm images, duplicates and disposable generated caches are retained recoverably in ignored local trash. Report images and the FK CSV stay tracked. Machine-specific review notes and JSON receipts are ignored local bookkeeping and are not dependencies of this write-up. Imported appearance assets remain tracked so a fresh clone can display the robot.
