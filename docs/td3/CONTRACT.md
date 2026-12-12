# TD3 backend ↔ workstation data contract

Schema version: **td3-contract/1** (11 Dec 2026). Owner: Claude (TD3 backend). Consumer: the workstation app in `scripts/td3/gui/`.

The backend writes every file below. The app only reads them, except for one file it may create: `STOP_REQUEST`. A field or column is never renamed inside a schema version. New columns may be appended at the end, so read CSVs by column name.

Status of each item (updated per gate): **[G0]** = specified only, **[G1]**/**[G2]**/**[G3]** = implemented and tested at that gate. See `GATE<n>.md` for evidence.

## 1. Units and words used everywhere

| Word | Meaning | Unit |
|---|---|---|
| global step | one accepted or rejected environment transition, counted across all stages of a run | step |
| stage step | the same, counted from the start of the current curriculum stage | step |
| episode step | 1..400 inside one episode | step |
| simulated time | episode steps × 0.05 | s |
| wall time | real elapsed time measured with `tic/toc` | s |
| increment, action | joint increment for one step | rad |
| error | distance from the TCP to the target that was active at the **start** of the step | m |
| return | sum of step rewards in one episode | dimensionless |
| learn call | one MATLAB `learn` iteration reported by `rlDataLogger` `AgentLearnFinishedFcn` (`AgentLearnCount`) | count |
| gradient step | critic or actor optimiser step reported by the same logger (`CriticGradientStepCount`, `ActorGradientStepCount`) | count |
| truncated | episode ended by the backend (stage budget reached or stop requested), **not** by the task. Never counted as success, timeout or violation. | flag |

Outcome values: `success`, `timeout`, `joint_limit`, `self_collision`, `truncated`.
Saturation: an applied increment with `abs(x) >= 0.0099` rad (tolerance 1e-4 rad below the ±0.01 rad bound).

## 2. Run folder layout

```
output/td3-<mode>-<runid>/            mode = smoke | dev ; runid = yyyyMMdd-HHmmss-SSS
  run.json                 immutable run identity, spec and actual agent options   [G1]
  spec.mat                 the validated spec as a MATLAB struct; read with td3_run_spec [G1]
  state.json               live status, rewritten atomically                       [G1]
  events.csv               timestamped events                                      [G1]
  episodes.csv             one row per training episode                            [G1]
  learning.csv             one row per training episode: learner activity          [G1]
  cases.json               the training cases of each stage (id, q0, targets); training runs only, evaluation folders hold cases.mat [G1]
  traces/index.csv         which episodes have a per-step trace                    [G1]
  traces/ep-<episode 6 digits>.csv   per-step training trace                       [G1]
  plots/stage-<n>.png, plots/learning.png                                          [G1]
  checkpoints/manifest.json                                                        [G2]
  checkpoints/<checkpointId>/agent.mat, checkpoint.json                            [G2]
  policy.mat               final agent + metadata; ONLY when status = completed    [G1]
  metadata.json            provenance (commit, dirty tree, shared-source hash)     [G1]
  STOP_REQUEST             created by the app to ask for a safe stop               [G2]
  run.lock                 pid of the one MATLAB process writing this run; created atomically, never taken over [G1]
  source/                  copies of the TD3 code and config at start, git status and uncommitted diff
  emergency/               only after a training error: agent.mat + emergency.json, NOT resumable
  worker.log               console of a background run (td3_launch only)           [G2]
  worker.pid               process id of the background worker (td3_launch only)   [G2]
```

`output/td3-cache/` is not a run: it holds cached training cases (`cases-<hash>.mat`, keyed by the shared-source hash, seed, count, stage and configuration) and is skipped by `td3_list_runs`. Folders that `train_agent("td3",...)` writes also start with `td3-smoke-`; they have no `state.json`, and `td3_list_runs` labels them `train_agent`.

`<mode>` is `smoke` (600 steps, fixed) or `dev` (development curriculum). Assessed training is **not** offered by this backend: it stays with `train_agent("td3","assessed",cfg)` and its `cfg.approved` gate.

## 3. `run.json` (written once at start) [G1]

```json
{
  "schema": "td3-run/1",
  "runId": "td3-dev-20261211-231500-123",
  "mode": "dev",
  "name": "baseline-defaults",
  "createdAt": "2026-12-11T23:15:00",
  "spec": { "...": "the full validated run spec, see section 10" },
  "stageSteps": [60000, 90000, 150000],
  "budget": 300000,
  "seeds": { "agent": 401, "train": [31, 32, 33] },
  "configuration": { "...": "projectConfig as used (shared, read-only), with rewardOverrides applied to reward" },
  "agentOptions": { "...": "actual rlTD3AgentOptions after overrides, from the built agent" },
  "overrides": { },
  "rewardOverrides": { },
  "sharedReward": { "...": "projectConfig().reward, for comparison" },
  "rewardDiffersFromShared": false,
  "resume": { "kind": "fresh | resume | continue-nonexact | warm-start", "from": "<checkpoint folder>", "fromRun": "<run id>", "fromGlobalSteps": 0, "parent": { "checkpoint": "ckpt-…", "kind": "periodic | stage-end | stop", "stage": 2, "stageUsed": [0,0,0], "globalSteps": 0, "episode": 0, "learnCallsTotal": 0, "criticGradientStepsTotal": 0, "actorGradientStepsTotal": 0 }, "notes": ["why this kind"], "missing": ["what was not restored, in words"] },
  "monitor": false,
  "matlab": "26.1.0.3346908 (R2026a) Update 5",
  "computer": "PCWIN64", "processor": "...", "cores": 20,
  "sharedSource": "<sha256 of the shared task code>",
  "source": { "td3Digest": "<sha256 of src/td3, scripts/td3, tests/td3 and projectConfig.m>", "files": [{"path","sha256"}], "gitCommit": "...", "gitDirty": true },
  "caseDigest": { "stage1": "<sha256 of that stage's cases>", "...": "one per stage started" }
}
```

`overrides` is empty for MATLAB defaults. Any override makes the run a named variant: `name` must not be `baseline-defaults`, and `spec.approvalNote` must say who approved it. `rewardOverrides` (TD3-only reward weights, e.g. `progressPerMetre`, `waypoint`) follow the same rule. They change `configuration.reward` for this run only; `sharedReward` keeps the projectConfig values, and `rewardDiffersFromShared` is true, so the GUI must flag that the run's returns are not on SAC's reward scale.

## 4. `state.json` (polled by the app) [G1]

Written to `state.json.tmp`, then moved over `state.json`, so a reader never sees half a file. `td3_launch` writes the first `starting` state (via its own `state.json.launch.tmp`) before the worker process exists and never writes it after the worker starts, except `failed` when the process cannot start; from then on `td3_train` is the only writer. That launcher state has no `pid`; `td3_run_state` reads it from `worker.pid`. It's rewritten at the end of every episode, at every status change and at every checkpoint. When training is running, that's at least once every ~10 s.

```json
{
  "schema": "td3-state/1",
  "runId": "...", "mode": "dev", "name": "baseline-defaults",
  "status": "starting | running | stopping | stopped | completed | failed",
  "stage": 2,
  "stageBudget": [60000, 90000, 150000],
  "stageStepsDone": [60000, 12345, 0],
  "globalSteps": 72345, "budget": 300000,
  "episodes": 190,
  "learnCalls": 18000, "criticGradientSteps": 36000, "actorGradientSteps": 18000,
  "wallSeconds": 1234.5, "trainingSeconds": 1010.2,
  "stepsPerSecond": 58.2,
  "recent": { "window": 20, "meanReturn": -3.1, "successRate": 0.0, "meanWaypoints": 0.4,
              "timeouts": 18, "jointLimits": 1, "collisions": 1, "truncated": 0 },
  "lastCheckpoint": { "id": "ckpt-0070123", "globalSteps": 70123, "savedAt": "..." },
  "stopRequested": false,
  "message": "Stage 2 running",
  "error": "",
  "pid": 12345, "startedAt": "...", "updatedAt": "2026-12-11T23:35:10"
}
```

- `trainingSeconds` is time spent inside `train()` only. `wallSeconds` also counts building each stage's cases, which takes 2–5 min per stage (`sampleCases` validates every case).
- `stepsPerSecond` covers the last 20 episodes: env steps ÷ training seconds, so it includes learning time but not case building.
- `lastCheckpoint` is `null` until the first checkpoint exists.
- **Interrupted:** the backend can't write this state when MATLAB dies. `td3_run_state` reports `status = "interrupted"` when the file says `starting`, `running` or `stopping`, `updatedAt` is older than 120 s, and process `pid` (or `worker.pid`) no longer exists. The app should show that and offer **Resume from checkpoint**, never "completed".
- `stopped` means the run ended early on request with a valid stop checkpoint. `completed` means every stage used its full budget and `policy.mat` exists. `failed` means an error. `error` holds the message, and the newest valid checkpoint is still listed in the manifest.

## 5. `episodes.csv` — one row per training episode [G1]

| Column | Unit / values |
|---|---|
| Episode | run-wide episode number, 1.. |
| Stage | 1, 2, 3 |
| StageEpisode | episode number inside the stage |
| GlobalStep | global step at the end of this episode |
| StageStep | stage step at the end of this episode |
| Steps | episode steps |
| CaseId | training case, e.g. `31-001` |
| Return | episode return |
| Outcome | success / timeout / joint_limit / self_collision / truncated |
| Truncated | 0/1 |
| Waypoints | targets completed, 0..4 |
| FinalDwell | dwell intervals at the end, 0..10 |
| FinalErrorM | m, active-goal error after the last step |
| MeanErrorM, MinErrorM | m, over the episode's steps (start-of-step target) |
| SaturationFraction | fraction of the 7×Steps applied increments that are saturated (see §1) |
| MeanAbsIncrementRad | rad |
| SquaredActionChangeRad2 | rad², Σ over steps of Σ joints (Δapplied)², first step against zero, as in `rolloutCase` |
| RewardProgress, RewardHold, RewardWaypoint, RewardSuccess, RewardActionChange, RewardStepCost, RewardTimeout, RewardFailure | the episode sum of each reward term, with its sign (penalties are ≤ 0). The terms add up to Return (checked to 1e-9 at every step) |
| SimulatedSeconds | s |
| WallSeconds | s, the run's wall time when this episode ended |

## 6. `learning.csv` — learner activity per training episode [G1]

One row per episode, aligned with `episodes.csv` by `Episode`. All values come from MATLAB's `rlDataLogger` `AgentLearnFinishedFcn`; nothing is derived from step counts.

| Column | Unit |
|---|---|
| Episode, GlobalStep | as above |
| LearnCalls | learn calls that finished since the previous row |
| LearnCallsTotal | cumulative learn calls over the whole run. MATLAB restarts `AgentLearnCount` at every `train()` call (one per stage); the backend adds the earlier stages, and a `resume` or `continue-nonexact` run starts from the checkpoint total |
| CriticGradientStepsTotal, ActorGradientStepsTotal | cumulative over the whole run, summed the same way |
| CriticLoss1, CriticLoss2 | mean over this row's learn calls; mean-squared TD error, return² |
| ActorLoss | mean over this row's learn calls that updated the actor; NaN if none. Equal to −mean Q(s, π(s)), return units |
| MeanAbsTDError, MeanTDTarget | mean over this row's minibatch samples; return units |

`NaN` means that no learn call happened in this window (warm-up, or MATLAB learned at another boundary). It's never filled with zero.

**When MATLAB learns (measured, R2026a TD3 defaults).** With `LearningFrequency = -1` the agent learns only when an episode ends: `floor(buffer length / MiniBatchSize)` learn calls, at most `MaxMiniBatchPerEpoch` (100). The actor is updated on every second learn call. **No learn call follows the last episode of a stage**, because that episode is cut by the stage budget and `train()` returns first. So the 600-step smoke run (one cut episode per stage) never changes the weights, in this backend and in `train_agent("td3","smoke")` alike; `LearnCalls` is 0 on such rows.

## 7. Per-step traces [G1 training, G3 evaluation]

**Training traces:** `traces/ep-<episode 6 digits>.csv`. They're saved for every episode in smoke mode, for every `traceEvery`-th episode in dev mode, and always for the last episode of each stage. `traces/index.csv` lists them: `Episode, Stage, CaseId, File, Outcome, Steps, GlobalStep`.

**Evaluation traces:** `output/td3-eval-<stamp>/TD3-<caseId>.csv` (a separate folder per evaluation, not inside the run). An evaluation folder has no `cases.json`: its case geometry and config are in `cases.mat` (variables `cases` and `cfg`); `cases.json` exists only in training run folders (section 2). They're the unchanged 49-column `rolloutCase` trace, so `episodeFrame` and the replay read them directly.

The first 49 columns of both trace kinds are identical (the `rolloutCase` layout):

`Step, ActiveWaypoint, ErrorM, Reward, Done, Dwell, Increment1..7, Q1..7, X, Y, Z, Requested1..7, Clipped1..7, Candidate1..7, HoldEvent, WaypointEvent, SuccessEvent, TimeoutEvent, Completed`

- `ActiveWaypoint` is the **old** target, the one the reward and `ErrorM` refer to.
- `Increment` is the applied increment. It's zero for a rejected unsafe candidate.
- `Requested` is the action the agent sent. In training that's the noisy action **after** MATLAB clipped it to ±0.01 rad: the raw pre-clip noise isn't observable.
- `Clipped` is the request after the environment's ±0.01 rad clip.
- `Q`, `X/Y/Z` are the pose after the step. On a rejected candidate the pose stays the same.

Training traces append: `Stage, Episode, GlobalStep, ErrorBeforeM, RewardProgress, RewardHold, RewardWaypoint, RewardSuccess, RewardActionChange, RewardStepCost, RewardTimeout, RewardFailure, Reason, Truncated`. `Reason` is empty while running, or the outcome on the final step.

Case geometry for replay is in `cases.json`: `{"stage1":[{"id","q0":[7],"targets":[[x,y,z]×4]}], "stage2":..., "stage3":...}`. Evaluation folders do not: they hold `cases.mat` (variables `cases` and `cfg`), written by `td3_evaluate`.

## 8. Checkpoints [G2]

```
checkpoints/
  manifest.json
  ckpt-0010023/            id = "ckpt-" + global step (7 digits)
    agent.mat              variables: agent, checkpoint
    checkpoint.json        same as the manifest entry
```

- **When:** at the first episode boundary after each multiple of `checkpointEvery` global steps, at the end of every stage, and on a safe stop. No checkpoint is ever taken mid-episode.
- **How:** written to `<id>.partial/`, reloaded and compared (the actor and critic learnables must be identical), then renamed to `<id>/`. Only then is `manifest.json` replaced (via `manifest.json.tmp`). A folder still ending in `.partial` is invalid and is never listed.
- **Contents:** the agent is saved with `AgentOptions.InfoToSave` `ExperienceBuffer`, `Optimizer`, `Target` and `PolicyState` all set to true. Those are MATLAB's defaults set to false, so a default save would drop the replay buffer, the optimiser moments and the target networks. Also saved: the global RNG state at the boundary, stage, stage and global counters, episode count and learn counters, and (from 12 Dec 2026) the effective `configuration`, the `td3Digest` of the TD3 code and the `caseDigest` per stage. Exactly what reload preserves is tested in `GATE2.md`.
- **After a training error** no checkpoint is written: the error can land between a step's counters and MATLAB storing that transition, so the last promoted checkpoint stays the resumable one. The agent is kept as `emergency/agent.mat` with `emergency.json` (`"resumable": false`), outside `checkpoints/` and the manifest; `td3LoadCheckpoint` refuses it.

```json
{
  "schema": "td3-checkpoints/1",
  "runId": "...",
  "latest": "ckpt-0070123",
  "checkpoints": [
    { "id": "ckpt-0010023", "kind": "periodic | stage-end | stop",
      "stage": 1, "stageSteps": 10023, "globalSteps": 10023, "episode": 26,
      "learnCallsTotal": 2400, "savedAt": "2026-12-11T23:20:01",
      "file": "checkpoints/ckpt-0010023/agent.mat", "bytes": 5123456,
      "verified": true,
      "contents": { "experienceBuffer": true, "optimizer": true, "targets": true, "rngState": true },
      "sharedSource": "<sha256>", "spec": "<sha256 of the run spec>" }
  ]
}
```

## 9. Stop request [G2]

- **To ask for a stop,** the app creates `<runDir>/STOP_REQUEST`, or calls `td3_request_stop(runDir)`. The content is optional: `{"requestedAt": "...", "by": "app"}`.
- **What the backend does:** it checks for the file every 20 environment steps. When it finds one, it sets `status = "stopping"`, ends the current episode as `truncated`, returns from `train`, saves a `stop` checkpoint, writes `status = "stopped"`, and exits. It never writes `policy.mat` for a stopped run.
- **Expected delay:** at most 20 steps plus one learn phase plus the checkpoint save. That's usually a few seconds.
- **The file stays** as a record. A run folder that already holds `STOP_REQUEST` can't be started or resumed in place: resuming writes a new run folder.
- **Native monitor:** the Stop button in MATLAB's monitor (`monitor=true`) is treated the same way. The stage ends short, a stop checkpoint is saved, and the status becomes `stopped` instead of the old budget assert discarding the agent.

## 10. Functions the app calls

All functions are on the path after `startup`. "Blocking" means the call returns when the work is done.

| Signature | What it does | Blocking? | Gate |
|---|---|---|---|
| `spec = td3RunSpec(mode, Name=Value)` | Default spec for `"smoke"` or `"dev"`, validated. Error on invalid values, with a readable message | yes, instant | G1 |
| `checks = td3_preflight(spec)` | Table `Check, Status (pass/warn/fail), Detail`: MATLAB and toolboxes, licences, paths, free disk, seeds (no 301), budget, overrides, resume compatibility | yes, ~10 s | G1 |
| `info = td3_inspect(outFile)` | Builds the agent as `makeTD3` does and returns the actual options, network layers and the untrained greedy-action scale. Writes JSON if `outFile` is given | yes, ~15 s | G0 |
| `runDir = td3_train(spec)` | Runs training in this MATLAB session. The app shouldn't call this from its UI thread | yes, minutes to hours | G1 |
| `spec = td3_run_spec(runDir)` | The validated spec a run started with (`spec.mat`), to copy, edit or resume from (set `resumeFrom`) | instant | G2 |
| `runDir = td3_launch(spec)` | Creates the run folder and `state.json` (`starting`), then starts a separate background MATLAB process running `td3_train`. The process is created through WMI (`td3StartMatlab`), outside the caller's process tree and job, so it keeps running when the caller exits or is killed. Returns at once | no | G2 |
| `td3_request_stop(runDir)` | Creates `STOP_REQUEST` | instant | G2 |
| `s = td3_run_state(runDir)` | Reads `state.json` and adds `interrupted`, `stale`, `ageSeconds`, `checkpointAgeSeconds`, `stopFile` and `hasPolicy`. With no `state.json` it returns `status = "missing"`; with one that cannot be parsed, lacks a required field (`runId, mode, name, status, globalSteps, budget, lastCheckpoint, startedAt, updatedAt`) or has a bad date, `status = "unreadable"` and the reason in `message` | instant | G1 |
| `runs = td3_list_runs()` | Table of `output/td3-*` training runs (not `td3-cache`, not `td3-eval-*`): `RunId, Mode, Name, Status, GlobalSteps, Budget, LastCheckpoint, StartedAt, Folder`, newest first. Status comes from `td3_run_state`, so it can be `interrupted`; a folder whose records cannot be used is listed as `unreadable` and the other runs still load | instant | G1 |
| `ck = td3_checkpoints(runDir)` | Table of the valid manifest entries. An unreadable `manifest.json` raises `td3:checkpoints`; a malformed entry is skipped with a warning | instant | G2 |
| `evalDir = td3_evaluate(source, EvalFolder="")` | Blocking. Frozen greedy rollouts on the 10 development cases (seed 201, stage-3 sampling, `evaluateCases`). `source` = a finished run folder (uses its `policy.mat`) or a checkpoint folder. Refuses a run whose config (with its reward overrides) or shared task code differs from today's (`td3CheckIdentity`). No exploration, no learning, nothing written into the run. Writes a new `output/td3-eval-<stamp>/` with `cases.mat`, the per-case traces, `episodes.csv`, `summary.csv` and `eval.json` (`td3-eval/1`, including `identity` with the run's and today's TD3 code digests), plus `eval-state.json` (`td3-eval-state/1`: `running`, then `completed` or `failed` with the error). `EvalFolder` is set only by `td3_evaluate_launch`; plain `td3_evaluate(source)` is unchanged | yes, ~1–2 min | native check passed on a 2000-step test run (57 s); the 300k evaluation is the runner's |
| `evalDir = td3_evaluate_launch(runDir, checkpointId="")` | Nonblocking: the GUI's Evaluate path. `""` = the run's `policy.mat`, else a verified checkpoint id from `td3_checkpoints`. Refuses a changed config or shared code before making a folder. Returns once `output/td3-eval-<stamp>/` has `eval-state.json` (`starting`) and `worker.pid`; a background MATLAB runs `td3_evaluate(source, EvalFolder=evalDir)` and writes `worker.log` | no | written; native check in `checkTD3LaunchContinue` (runner, after the 300k run) |
| `evals = td3_list_evals()` | Index of `output/td3-eval-*`, newest first: `EvalId, Status, RunId, Checkpoint, Successes, Cases, Waypoints, MedianFinalErrorM, CreatedAt, Message, Folder`. Status: `starting`, `running`, `completed`, `failed`, `interrupted` (worker process gone) or `unreadable`. Older folders without `eval-state.json` count as `completed` only when `eval.json` exists. Never runs or invents an evaluation | instant | native check passed |
| `T = td3_actor_probe(runDir, checkpointIds=[])` | Read-only frozen look at a run's actor and critic: for each checkpoint (default: all; `"fresh"` = the untrained seed-401 agent), weight norms, recorded L2 factors, and the greedy noise-free action on the start observations of the 10 seed-201 stage-3 cases (mean \|a\|, spread across observations, cosine with the downhill joint direction), plus the critic's action slope and Q(s,0). Columns are defined in the file header. No training, no rollouts, nothing written | ~1 s per checkpoint | native run on runs 1, 2 and the check run (`docs/td3/evidence/run3-prereg/`) |
| `replay = td3_replay(source, which, Parent=[])` | Owned by the GUI (Hephaestus): see the header of `scripts/td3/td3_replay.m`, which is authoritative. Reads saved traces only (an evaluation folder from `td3_evaluate`, case `which`); no rollouts, no media files | — | GUI side |

### Run spec fields (`td3RunSpec`)

| Field | Default | Meaning |
|---|---|---|
| mode | — | `"smoke"` (600 steps: 120/180/300) or `"dev"` |
| name | `"baseline-defaults"` | experiment name; lowercase letters, digits and `-` |
| budget | 600 smoke / 300000 dev | total env steps; split by the shared `cfg.stageShares` exactly as `train_agent` does |
| checkpointEvery | 200 smoke / 10000 dev | env steps between periodic checkpoints |
| traceEvery | 1 smoke / 20 dev | keep a per-step trace every N-th episode |
| monitor | false | true opens MATLAB's Training Monitor (`Plots="training-progress"`, `Verbose=true`); telemetry files are written either way |
| overrides | struct() | TD3-only agent options (allowed keys: `fieldnames(td3ApplyOverrides())`); empty = R2026a defaults |
| rewardOverrides | struct() | TD3-only reward weights (allowed keys: `fieldnames(projectConfig().reward)`, finite and >= 0); applied to this run's copy of cfg only, never to projectConfig, the env code or SAC |
| approvalNote | "" | required when overrides or rewardOverrides is not empty |
| resumeFrom | "" | checkpoint folder, or a run folder (its latest checkpoint), to continue from, always into a new run folder. The kind follows `td3Continuation` (below); `td3_preflight` applies the same rule, so `td3_launch` can continue too. `run.json` `resume.notes` says why, `resume.missing` what was not restored, `resume.parent` the parent's own counters |

### Continuation kinds (`td3Continuation`, 12 Dec 2026)

| Kind | When | What carries on | What to call it in the UI |
|---|---|---|---|
| `resume` | stage-end checkpoint, same mode, budget, overrides, reward, config and TD3 code | weights, buffer, optimiser, counters, curriculum position, RNG; the next stage starts a new `train()` call exactly as an uninterrupted run does | "Resume (stage boundary)". Matched the uninterrupted run within 5e-8 in the Gate 2 short-defaults check only: not proven for every configuration |
| `continue-nonexact` | same settings and config, but a mid-stage or stop checkpoint, or changed TD3 code | the same, but `train()` restarts inside the stage, so MATLAB's loop counters, noise and update phase differ (Gate 2: weight gap 0.166 from a mid-stage checkpoint) | "Continue (not exact)". Never "resume" |
| `warm-start` | mode, budget, overrides or config differ, or the checkpoint records no config (made before 12 Dec 2026; its reward is then taken from its own `run.json`, and the continuation is refused if that cannot be established) | weights, buffer, optimiser; counters restart at stage 1; agent options are rebuilt from the R2026a defaults plus this spec's overrides (a removed override does not stay active) | "Warm start" |
| refused | `rewardOverrides` (or the effective reward) differ from the parent's | nothing: the buffer would mix transitions scored with two rewards | preflight fails: start a fresh run |

### App rules this contract relies on

- **One writer per run.** The trainer creates `run.lock` atomically (create-if-absent); a second writer fails, and an existing lock, live or stale, is never taken over. A folder that already holds run data is refused: start a new run. The app never writes into a run folder except `STOP_REQUEST`.
- **No numbers before files.** When a file is missing, show an empty state. Never estimate counters.
- **No seed 301.** `td3_evaluate` only uses `cfg.tuningSeed` (201), and `td3_preflight` fails any spec that touches 301.
