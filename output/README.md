# Reading the Progress 2 outputs

Run `run_all` from the repository root in MATLAB. It prints what each step does, reuses matching local evidence and opens the imported Panda and an interactive replay of saved episodes. No training or video recording is part of that command. Required local toolboxes are Robotics System Toolbox, Reinforcement Learning Toolbox, Deep Learning Toolbox; image display uses `image`, which is base MATLAB. The implementation was originally run on R2026a Update 5.

## Which folders to open

| Retained folder | What it answers |
| --- | --- |
| `robot-20261129-113638-008` | What the imported Panda looks like at home and task start; `home.png`, `task-start.png` and FK coordinates. |
| `robot-checks-20261129-112000-669` | Whether the report FK and fixed-assembly collision convention agree with MATLAB. |
| `visual-checks-20261129-112016-074` | Whether importing appearance preserved all body transforms and collision outcomes over 20 configurations. |
| `agent-interfaces-20261129-112049-846` | Whether SAC/TD3 accept 20 observations and produce seven actions, with no training updates. |
| `validation-20261129-112053-151` | Resets, transition-rule tests, two hand-written action scripts and the 30-case random baseline. Start here for task behavior. |
| `workspace-20261129-113628-958` | Sampled reachable positions and translational manipulability. |

The old arm and repeated runs are recoverably archived under `local/trash-20261129/`, preserving their original relative paths. Cleanup receipts are ignored local bookkeeping. The three retained analysis runs above are the ones cited by the working update. Other diagnostic kinds are distinct checks, not duplicate analyses.

## Validation files

`Random-102-001.csv` means **Random controller, case seed 102, first sampled case**. There are 30 such files. Case sampling uses seed 102; random action sampling uses seed 103. They are baseline evidence, separate from the final assessment cases. Each row is one transition after its candidate has been accepted or rejected. The initial pose is in `cases.mat`.

| Trace column | Meaning and calculation |
| --- | --- |
| `Step` | Transition count, starting at 1. Simulated elapsed time is `Step * cfg.dt`. |
| `ActiveWaypoint` | Target index **before** the step. Error and reward refer to this target even on a completion step. |
| `ErrorM` | Euclidean distance in metres from the accepted hand position to that old target. A rejected step retains the previous position. |
| `Reward` | Safe step: `20*(before-after) + 0.05*H + 4*W + 8*S - 0.01*sum((delta-previous).^2) - 0.01 - 4*T`, with the current provisional weights. Unsafe step: only `-12`. `previous` is the increment applied on the preceding step, initially zero. |
| `Done` | 1 for success, joint-limit rejection, self-collision rejection or step-400 timeout. |
| `Dwell` | Number of consecutive complete intervals inside 0.02 m of the active target. Both endpoints must be inside; arrival earns no dwell. Clears on exit or target advance, and stays at 10 on final success. |
| `Increment1` through `Increment7` | Applied joint increments in radians. Clipped request on a safe step, seven zeros on rejection. |
| `Q1` through `Q7` | Accepted arm joint coordinates in radians after the step. |
| `X`, `Y`, `Z` | Accepted fingertip-point (`panda_hand_tcp`) FK position in metres. |
| `Requested1` through `Requested7` | Controller request before clipping, in radians. |
| `Clipped1` through `Clipped7` | Each request independently clipped to +/-0.01 rad. This may still be rejected by safety checks. |
| `Candidate1` through `Candidate7` | Previous joint pose plus the clipped request, in radians. Logged even when unsafe. |
| `HoldEvent` (`H`) | 1 when this interval qualifies for dwell credit. |
| `WaypointEvent` (`W`) | 1 on the tenth qualifying interval, once per target. |
| `SuccessEvent` (`S`) | 1 only when target 4 completes. |
| `TimeoutEvent` (`T`) | 1 for an incomplete safe step at the time limit. Final success wins if both occur on step 400. |
| `Completed` | Number of completed targets, 0-4. Unlike the active index, this distinguishes final success. |

`ordered-success.csv` follows the known safe route and holds at W1-W4. Its plot shows error, active target, reward, dwell and termination. The completion marker reaches 10 even when the next observation has reset dwell to zero. `interrupted-hold.csv` begins inside W1 for five intervals, moves out, clears dwell and eventually times out. These use the same trace columns. `comparison.png` plots baseline success rate, completed targets and final active-target error.

| File | Columns or contents |
| --- | --- |
| `resets.csv` | `CaseId`: seed and case number. `CollisionFree`: 1 if the initial configuration is safe. `SamplingAttempt`: outer route draw accepted. `WitnessBudgetSteps`: sum of `ceil(max(abs(qNext-qCurrent)./maxIncrement))` over four segments, plus `4*holdSteps`. `Q1`-`Q7`: start angles in radians. All 20 resets were actually returned by `rlFunctionEnv.reset`. |
| `episodes.csv` | One summary row per controller and case. See metric definitions below. `Controller` identifies the policy. |
| `summary.csv` | `Controller`, `Metric`, `Mean`, `SD`: arithmetic mean and sample standard deviation (`N-1` denominator) of each episode metric. Boolean means are fractions, e.g. Success=0.5 means 50%. |
| `outcomes.csv` | `Outcome`: success, joint_limit, self_collision or timeout. `Count`: number of episodes in that category; counts sum to 30. |
| `test_results.csv` | `TestId`: rule/requirement label. `Status`: PASS if its assertions returned. `Evidence`: what was exercised, distinguishing controlled task-state fixtures from real model safety cases. |
| `cases.mat` | `cases`: 20 reset cases; `baseline`: 30 random-policy cases; `cfg`: generating configuration. Each case contains `id`, `q0`, four XYZ `targets`, a 7-by-5 joint `witness`, `samplingAttempt`, and `routeSteps` excluding holds. The policy receives XYZ error, never this witness. |
| `resets.mat` | Reset cases and their configuration. |
| `safety-fixtures.mat` | Valid and invalid joint vectors on actual joint-limit and self-collision boundaries. |
| `scripted-cases.mat` | `original`: positive case. `successActions`: its 7-by-N requests. `caseData`: interrupted-hold case. `actions`: interrupted-hold requests, followed by zeros after the queue ends. |

Episode metrics in `episodes.csv`:

| Column | Calculation |
| --- | --- |
| `CaseId`, `Termination` | Sample identifier and terminal reason. |
| `Success`, `JointLimit`, `Collision` | 0/1 terminal outcome indicators. |
| `Waypoints` | Final completed-target count. |
| `Return` | Sum of the per-step rewards. |
| `FinalErrorM`, `MeanErrorM`, `MaxErrorM` | Last, arithmetic mean and maximum of the trace's old-active-target errors. |
| `MeanIncrementRad`, `MaxIncrementRad` | Mean and maximum absolute applied increment, over every joint and step. |
| `SquaredActionChangeRad2` | Sum over joints and steps of squared successive applied-increment differences, including the initial zero increment. |
| `SimulatedSeconds` | Number of transitions times 0.05 s. |
| `WallSeconds` | Elapsed transition-loop time measured with tic/toc; reset is excluded. |

## Workspace and manipulability

`workspace-samples.csv` has `Q1`-`Q7` (uniform draws within joint limits, radians), `X/Y/Z` (hand FK in metres), `safe` (no joint-limit or adopted self-collision failure), `inBox` (XYZ within the task box, independently of safety), and `manipulability` (m^3). Both flags must be true for a safe task-box point.

For each joint configuration, `Jv = geometricJacobian(...)(4:6,1:7)` in conceptual notation: rows 4-6 are linear velocity, and arm columns 1-7 exclude the fingers. The metric is `prod(svd(Jv))`, the product of its three singular values, equivalent to the volume scale of the translational velocity ellipsoid. Larger values indicate greater local translational dexterity for that configuration. This is a sampled estimate; it does not prove full workspace coverage or provide a unique value per XYZ position. No separate singularity analysis is performed.

The left plot includes safe samples across the workspace; the right includes safe samples inside the black task box. Colours show the metric. `workspace.mat` contains the same sample table and configuration. The retained run used 20,000 draws, seed 464128: 17,480 safe configurations, including 771 inside the task box (the earlier 2,000-draw run gave 1,749 and 73). Both are set by `cfg.workspaceSamples` and `cfg.workspaceSeed`.

## How to read the replay

`run_all` opens the replay at the end. To open only existing evidence without running analyses or exporting media:

```matlab
startup
animate_episode(fullfile(pwd,"output","validation-20261129-112053-151"))
```

The demo list contains Success, Timeout (interrupted hold), Joint limit, Self-collision and Random baseline. A second picker selects any of the 30 random case numbers. The figure initially pauses at step zero so the reset can be inspected. Play/Pause controls playback; the slider selects a stored step and pauses. Speed changes playback pacing, not the simulated time shown in the panel. Selecting a different episode starts paused at its reset pose. Play at the end restarts that case. Closing the figure stops and deletes its playback timer. Drag the arm to rotate the view; the axes toolbar adds zoom, pan and restore. The camera stays where you leave it during playback, and the view picker (3D, Top, Front, Side) also resets any zoom or pan.

The reset strip shows the case ID, seven start angles and their offsets from task-start, in radians. Sampled starts are task-start plus a reproducible seeded offset, with per-joint spreads of 0.10-0.12 rad. The interrupted-hold demo is explicitly labelled as a derived start near W1, rather than a fresh random draw. The saved configuration supplies playback timing when no configuration is passed.

The panel shows step/time, active waypoint, current-target distance in mm, consecutive dwell out of ten, the selected step's reward and completed-target count. Blue is the active target, green is completed, grey is pending; the blue trail contains only the accepted hand positions up to the selected step. A rejected unsafe candidate is never drawn as an accepted pose. The outcome banner is neutral while running, green for success, red for a joint limit or self collision (with the reason), and amber for timeout. Scrubbing backwards restores the corresponding earlier state.

On a completion step, the panel and markers advance to the next target. Its distance is recomputed to that new active target. The CSV's `ActiveWaypoint`, `ErrorM` and that step's reward still refer to the old target; this is intentional. Final success keeps W4 active, all four markers green and dwell ten.

**Workspace + task box** is off initially. It shows the newest saved `workspace-*/workspace-samples.csv` with safe samples only, coloured by translational manipulability, plus the wireframe task box and a colour scale. The checkbox tooltip names the run. This reads the existing sample count; it does not run sampling or change settings. No workspace file means the checkbox is disabled. A sampled cloud does not prove that every position is reachable.

The workspace plotting is adapted from my earlier [Doritos MK2 project](https://github.com/ahmed-2114/doritos_vs/tree/f65422e5bdbe0684f8b37faed6419d617196c929): `doritos_matlab/main_files/delta_workspace.m` supplies the transparent point cloud, parula colour map, equal axes and 45/25 degree view; `delta_manipulability_space.m` (`create_analysis_figure` / `scatter_metric`) supplies colouring sampled points by manipulability. `plotWorkspaceSamples` shares that adapted style between analysis and replay. Panda FK, collision checks, metre units and translational Jacobian remain specific to this project; Delta FK/IK and singularity code are not used. The local reference folder holds the two original source files and their revision; the sandbox could read GitHub but could not complete the requested Git clone.

Older validation runs contain only the first two scripts. Add the new failure demos without changing that run, repeating analyses or exporting media:

```matlab
startup
folder = fullfile(pwd,"output","validation-20261129-112053-151");
record_failure_demos(folder)
animate_episode(folder)
```

The recorder uses the saved original reset and collision fixture. Joint 1 receives a constant positive increment until a limit rejects a step. The collision script approaches the known colliding fixture with bounded increments. Both are complete rollouts through the ordinary reset/step functions, with assertions for the intended reason, exclusive failure reward (currently -12), zero applied increment and unchanged accepted pose at rejection. The new CSVs use the same 49 transition columns as every other trace.

`record_failure_demos` creates/reuses a separate `termination-demos-*` folder, bound to the selected validation MAT inputs by the evidence receipt. The replay accepts such an extension only when its case and configuration match the selected validation. If no failure demo has been recorded, selecting it gives a recording instruction; no outcome is fabricated. Fresh validation records these files directly in its validation folder, includes two `DEMO-*` PASS rows in `test_results.csv`, and records four scripted traces in metadata. Random-baseline counts and metrics remain separate.

| New file | Contents |
| --- | --- |
| `joint-limit.csv`, `self-collision.csv` | Complete reset-to-rejection traces; same transition columns as above. |
| `failure-summary.csv` | `Demo`: script identifier; `TerminalStep`: last trace step; `TerminalReward`: last step reward; `Termination`: actual reason returned by the task. |
| `failure-cases.mat` | `caseData` and `cfg`: exact reset/settings; `jointAction`: steady joint-1 request; `goal`: colliding fixture; `travelSteps`: planned bounded interpolation count; `jointResult` / `collisionResult`: actual episode metrics. |

`checkEpisodeReplay(validationFolder)` (after recording the failures) checks all four terminal demos and the saved-state interpretation and exercises scrubbing, picking cases, speed, the free camera and view presets, workspace visibility and timer cleanup in a live figure. It exports nothing. The replay adds only base MATLAB UI/timer functions to the existing robot display requirements.

## Robot diagnostics

`forward-kinematics.csv` records `Configuration` (`home` or `task-start`), `Frame` (`panda_hand_tcp`, the point between the fingertips), seven `Q*Rad` angles and `XM/YM/ZM` position. `fk-collision.csv` records `Pose`, hand-flange FK `X/Y/Z` (the Progress 1 report numbers), fingertip-point `TcpX/TcpY/TcpZ`, `ParentOnlyCollision`, and `AdoptedPolicyCollision`. Its `task-start` row is `cfg.startCenter`, the same pose as `task-start.png` and the report's `qReady`. The parent-only test includes a mesh overlap in the rigid link7/hand assembly; the adopted policy excludes that fixed overlap. Home remains a diagnostic pose, not a valid task reset.

`robot-checks.mat` holds the numbers behind that table:

- `transforms` is 4×4×2: the pose of `panda_hand` expressed in the robot base frame (homogeneous transform) at home (page 1) and task-start (page 2). Rotation in rows/columns 1-3, position in metres in column 4.
- `pairs` is a 2×1 cell, one per pose. Each entry is an N×2 list of body index pairs `[i j]` that the parent-only check reported as overlapping (NaN separation), indexed in `model.tree` body order. These are the parent-only check's findings, not a list of skipped pairs. The adopted policy skips only the fixed link7/hand overlap (`model.collisionSkips`), so at home it still reports a collision.
- `maxDifference` is the largest Frobenius-norm change in the `panda_link7`→`panda_hand` transform over 100 random joint configurations (seed 464127). A value below 1e-10 shows the hand is rigidly fixed to link7, which is why excluding that overlap is safe.
- `cfg` is the configuration used.

Simulink is parked under ignored `archive/simulink/`. Its historical `simulink-checks-*` output stays local and is outside the six active evidence kinds. The live MATLAB animation is independent of Simulink.

## Reuse and provenance

`metadata.json` preserves original generating configuration, seeds, source fingerprint and machine/MATLAB details where recorded. It stays historical when explanatory comments are added. `reuse.json` is a separate current reuse receipt: configuration, a SHA-256 digest of project MATLAB sources and imported assets, a digest of any earlier-run files the step reads, and hashes of every file in that run. `runEvidence` checks it before reusing a folder. Missing, changed or damaged evidence triggers that step again; it is never silently treated as current.

The cited results were regenerated natively on 29 November after the code reorganization, the failure demos and the change to 20,000 workspace samples. Validation results match the earlier runs apart from wall-clock timings, and all 19 tests pass. Changed code or settings invalidate old reuse receipts; they are never silently restamped. A fresh checkout generates missing evidence, and later matching runs reuse it.

## Random scenario batches

`random_runs(n,seed,Show=true)` creates an ignored `random-runs-<timestamp>/` folder. It does not reuse or modify validation evidence. `Show=false` still exports PNGs, with every plot hidden. A complete shuffled deck of five contains each intended scenario once; a shorter batch is a prefix of that deck. Appending continues the deck rather than starting it again. The same batch seed, configuration and code reproduce the order, resets, drive parameters and transitions, including when runs are appended one at a time. Timestamps differ.

| File | Contents |
| --- | --- |
| `Run-001.csv`, etc. | The same 49 transition columns as `rolloutCase`, described above. One reset-to-termination episode per file; no synthetic terminal rows. |
| `Run-001-reward.png` | Step reward against `Step * cfg.dt` in seconds. |
| `Run-001-return.png` | Cumulative sum of rewards against simulated time, starting at zero. |
| `total-return.png` | All cumulative returns overlaid, stopping at each run's terminal step. Colours and legend show actual termination: green success, amber timeout, red joint limit, purple self-collision. Separate figures are used for reward and return. |
| `runs-log.csv` | One summary row per completed run; columns below. |
| `random-runs.mat` | `cfg`, batch `seed`, the `runs` log table, and `records`: run ID/seed, intended scenario, exact reset `caseData`, drive `plan` and actual termination. Plans contain queued actions, noise amount, hold length, selected joint/direction, or collision goal/interpolation count as applicable. `derivedReset` identifies the interrupted-hold start near W1. Only fields relevant to that scenario are used. No controller handles are saved. |
| `metadata.json` | Configuration, batch seed, per-run seeds in log order, run count, MATLAB/computer information and normal source/git provenance. |

| Log column | Meaning and calculation |
| --- | --- |
| `RunId` | Sequential filename stem within this batch, starting at `Run-001`. |
| `Seed` | This run's reset and drive seed. For each deck, add 0/1/2/3/4 to the batch seed for success/timeout/joint-limit/self-collision/random, then add five per later deck. Reset sampling and drive generation use independent streams with this same seed. Reproduce one case with `sampleCases(model,cfg,Seed,1,3)`; the timeout script then derives its near-W1 start. |
| `Scenario` | Intended drive: `success`, `timeout`, `joint_limit`, `self_collision` or `random`. |
| `Termination` | Actual reason from the environment, independently of the intended drive. A limit drive can collide first, for example. |
| `Steps` | Number of transition rows, including the terminal transition. |
| `SimulatedSeconds` | `Steps * cfg.dt`; currently each transition is 0.05 s. |
| `Return` | Sum of all trace `Reward` values, including the terminal reward. |
| `Waypoints` | Trace `Completed` on the last row. |
| `FinalErrorM` | Last trace `ErrorM`, measured to the waypoint active before the final transition. |
| `TimestampUTC` | UTC completion time in ISO 8601 format; wall-clock information, not simulated time. |

The success drive shares the validation action queue and holds at each witness. Random pacing noise is drawn between 2 and 5 percent, reduced to fit the existing per-joint increment limits; the endpoint and number of steps for each route segment stay unchanged. The interrupted hold shares the validation bisection/start derivation, holds for a seeded 1-9 steps, then returns along the checked segment and waits. The limit drive chooses one of seven joints and either sign. The collision drive shares the safety fixture search and approaches its real colliding candidate with bounded increments. The plain random policy draws every joint request uniformly within its increment bound. None changes the task state or assigns an outcome; all use `rolloutCase` and the real reset/step functions.

**Randomize** in `animate_episode` starts a separate random-runs session on its first press. Each press appends one trace, log row, two per-run plots and a selectable replay episode, then refreshes the session's total graph. It selects the new episode paused at step zero; the reset strip shows its scenario and seed, and labels a derived hold-test start explicitly. Existing playback, camera and workspace controls still apply. The second picker includes both saved baseline cases and new session runs. With no press, replay stays read-only. The visible graph can be closed independently; the next press opens it again.

For scripted use, `random_runs(1,seed,Folder=folder)` appends only to a `random-runs-*` folder under this repository's `output/`, requiring the same seed and configuration. `Configuration=cfg` lets a caller use the configuration saved with a replay. A validation folder is rejected as an append target. `checkRandomRuns(validationFolder)` checks four actual terminal outcomes, log/trace agreement, PNGs, deterministic append and two button presses without writing to the selected validation. Run it natively after the ordinary evidence/replay checks.
