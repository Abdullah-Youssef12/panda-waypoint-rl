# TD3 workstation app

The TD3 workstation is a single light-themed dashboard in the same visual family as the Progress 2 replay viewer and Doritos UI: all six modes stay visible, with tinted task panels, readable settings help, coloured actions with text labels, and a larger Panda replay beside recorded status. Configure edits a draft; Start and background development Evaluate require confirmation, Stop requests a safe checkpoint boundary, and continuation prepares a draft for review. Saved replay includes speed, camera presets, step controls and scrubbing; opening or closing the app never starts or stops training. Export remains disabled because there is no backend API.

Open from MATLAB R2026a at the repository root:

```matlab
startup; addpath('scripts/td3/gui');
app = td3_workstation;
```

**Status, 12 Dec (backend pass 2, native-checked).** Works: Configure with presets including run 3's spec (`p3-td3-300k-v2-lr3e-4-actorl2-0`); Check draft + preflight; Start/Stop, where Start launches the worker as a detached process (WMI, outside MATLAB's process tree) that keeps running when the app or MATLAB closes; checkpoint continuation through preflight, labelled non-exact; Train curves; Observe replay of training episodes and evaluation cases with Play/Pause, Step, Back and scrub; Diagnose cards; Compare & Tune; Evaluate, which asks first and then runs a frozen greedy evaluation of the selected checkpoint on the 10 seed-201 cases in a background MATLAB (about 2 minutes; the result appears in the table when finished). Still disabled: Export (no API), and anything touching final seed 301, assessed training or submission. Known limits: run 3 shows as interrupted because its worker was killed at about 11:54 (last checkpoint `ckpt-0160083`).

**Readiness pass, 12 Dec.** The header has a checkpoint selector that defaults to the run's newest verified checkpoint and feeds Evaluate and checkpoint continuation. Observe plays at real time (one recorded step per 0.05 s of simulated time), marks the playback step on the trace plot, fits the 3D view inside its panel with fixed reach limits and hides the toolbox corner triad; the `show` warning is suppressed. Evaluate lists the selected evaluation's per-case results with readable headings. Compare diffs recorded settings one leaf per table row, keeps complete objects in Full recorded details, and defaults to the selected run against the newest other run. Screenshots of all six tabs on run 3, before and after this pass, and the check log are in `docs/td3/evidence/app-ready/`. Known issue for Ahmed: `td3ProcessAlive` checks the lock's PID only, so if Windows reuses run 3's old PID the header can briefly show it as running with a held lock. That is a safety check, so it is left unchanged.

The entrypoint locates the repository relative to its own file. For a hidden check, use `app = td3_workstation(string(pwd),"off"); close(app);`. Opening, refreshing, loading presets and replaying never start training. Start requires a configuration confirmation (Cancel is the default), then backend preflight and `td3_launch`. A live or unverified `run.lock` is shown in the header and warned about again in that confirmation. Closing the app deletes both app timers and replay graphics; it does not stop a worker.

## What is implemented

The one-window `uifigure` has a shared run selector/status header and six tabs: Configure, Train, Observe, Diagnose, Compare & Tune, Evaluate & Export. Every displayed setting has a plain label, units, meaning, reason, valid range and provenance. Basic/Advanced changes the number of settings shown. Status uses text/icons; replay targets say pending/active/done as well as changing colour.

**Configure.** The initial draft is `baseline-defaults`, smoke mode, 600 steps, checkpoint interval 200, trace interval 1 and logical `monitor=false`, matching `td3RunSpec`. The table separates draft values/overrides from inspected values. With no selected run, options come from `docs/td3/evidence/gate0/td3-options.json`, labelled **R2026a default as built by makeTD3, inspected 11 Dec**. Selecting a run replaces them with that run's `run.json.agentOptions`; absent run options stay unavailable. The complete immutable configuration and actual option object are readable below the table.

Presets `dev-tuned-v1` and `dev-tuned-v2-reward` load complete recorded specs from matching `output/td3-dev-*/run.json` files, newest matching name first. Missing presets report that their recorded source is unavailable. No approval note is manufactured. At this handoff their sources are:

- v1: `output/td3-dev-20261212-010204-655/run.json`.
- v2: `output/td3-dev-20261212-011915-595/run.json`.

Both contain exploration std/floor/decay `0.003 / 0.001 / 1e-5`, target smoothing std/floor/clip `0.002 / 0.002 / 0.005`, actor/critic rates `0.001`, replay capacity `1000000`, and warm-up `2000` steps. V2 also contains run-local reward weights `progressPerMetre=50`, `waypoint=10`. The presets retain the recorded 30000-step development budget, trace/checkpoint intervals and approval note. A reward-variant warning appears in Configure/Train: these returns are not on the shared SAC reward scale. Loading a preset changes only the draft; agent/reward override rows remain read-only. The supported basic fields and trace interval can be edited. Check draft + preflight shows the backend's actual Check/Status/Detail rows without launching.

**Train.** Run discovery and stale/interrupted status use `td3_list_runs` and `td3_run_state`. The app reads real state counters/timing/recent outcomes, `episodes.csv`, `learning.csv`, `events.csv` and verified entries from `td3_checkpoints`/the checkpoint manifest. Return is plotted against recorded global steps; learner/events/episode tabs show saved columns. Missing rows are explicit empty states; an incomplete final CSV append is ignored. Learner `NaN` remains `NaN`, never zero loss. Throughput is labelled steps per training second, excluding case preparation as the contract specifies. Safe stop calls `td3_request_stop`; its acknowledgement asks the operator to wait for stopped state and a verified checkpoint.

**Observe.** Select a saved noisy training episode or greedy frozen evaluation case, then Load saved trace. Embedded robot rendering uses the shared `pandaModel`, `pandaVisualModel`, `pandaPose` and `episodeFrame`. The app owns Play/Pause, Reset, Back, Step and scrub controls, plus 0.25x/0.5x/1x/2x/4x playback speed and four camera presets. At 1280x860 the transport uses two rows; the slider gets 46 pixels so ticks remain readable. A fixed waypoint-state key replaces overlapping world-position state labels without moving targets. Recorded error, dwell and seven applied/requested increments can be plotted. The frame readout distinguishes the post-transition active pose target from the old reward target and recorded error. Training requests are explicitly labelled as already clipped by MATLAB; pre-clip exploration noise is unavailable. Playback never pauses learning. Changing the selected run releases the old replay. Evaluation discovery supports both the contracted nested layout and the current sibling `output/td3-eval-*` layout, matched by `eval.json.runId`.

**Diagnose.** Ten searchable symptom cards, six phase cards, three Continue/Investigate/Stop rules and checkpoint explanations come from `cards.json`. The guide's original card wording/source fingerprint is retained; setting help is structured in the same file. No automatic diagnosis or tuning occurs.

**Compare & Tune.** Recorded configurations, actual agent options, source/case digests when present, continuation disclosures and state metrics can be compared. Copy full spec creates a fresh draft, including overrides/reward/note, and clears `resumeFrom`. This does not establish fair matched-case evaluation or write a persistent decision log.

**Checkpoint continuation.** Prepare checkpoint continuation uses `td3_run_spec` and a backend-listed verified checkpoint to populate a complete draft with `resumeFrom`. It does not launch. Start still requires confirmation and preflight. Preflight accepts a verified `resumeFrom` checkpoint and reports it as `continue-nonexact` with its reasons. The app labels continuation conservatively and exposes `resume.missing`; it makes no exact-resume claim.

## Replay API

```matlab
r = td3_replay(runFolder,episodeNumber,Parent=ax);
r = td3_replay(evaluationFolder,caseId,Parent=ax);
r.render(0);                 % saved reset pose
r.render(r.n);               % final saved frame
frame = r.frame(1);           % shared episodeFrame fields plus trace diagnostics
r.close();                   % release replay graphics; supplied axes survives
```

The returned struct has `n`, `render`, `frame`, `trace`, `caseId`, `label`, `dt`, `figure`, `holdSteps`, `camera` and `close`. `r.camera(k)` with `k=1,2,3,4` selects 3D, top, front or side view; `holdSteps` is the recorded dwell requirement for the status readout. Embedded replay creates neither a figure nor a timer. Omitting Parent creates a standalone viewer with its own transport/timer; the return value is still the replay struct and `r.figure` is its window. This replaces the previous validation-folder/copying adapter. No rollouts, task-rule implementation, output folders, media or policy loading occur in replay. Training geometry/config come from `cases.json`/`run.json`; the current evaluator's saved `cases.mat` contains its native cases and cfg. A future JSON evaluation layout must also supply the recorded configuration. The backend must update CONTRACT.md's old figure-return signature to this interface.

## Adapter and remaining backend work

All data reads/backend calls are isolated in `scripts/td3/gui/td3DataAdapter.m`; replay's own trace/geometry reads live in its owned entrypoint. Actions are `snapshot`, `detail`, `preset`, `validate`, `spec` (validated backend spec without launch), `preflight`, `continuation`, `start`, `stop`, `evaluate` and `replay`. Full specs are forwarded through named arguments; unknown fields fail instead of being silently discarded. The app does not change shared configuration, reward source, SAC, IK or task rules.

Evaluate calls `td3_evaluate_launch(runDir,checkpointId)` after a confirmation (Cancel is the default) and lists the run's results from `td3_list_evals`; starting is not completion. Export remains disabled: no export API is defined. Assessed training, final seed 301 and submission remain locked.

Code-lead requests, exact native checks and the current integration disposition are in `scripts/td3/gui/handoffs/20261212-0152-hephaestus-to-backend-pass2.md`. Backend correctness/safety review remains Nyx's separate responsibility. The native style verification below covers the current app; backend correctness and training review remain separate.

## Verification

**Style pass, 12 Dec, native MATLAB R2026a.** All touched MATLAB files passed `checkcode` with zero messages. `td3_gui_selfcheck`, both training/evaluation branches of `td3_replay_selfcheck`, and `docs/td3/evidence/run3-app/appcheck.m` passed; the final log ends `APPCHECK_PASS` and `STYLE_ALL_PASS figures=0 timers=0` (`docs/td3/evidence/app-ready/style-validation.log`). The checker's evaluation-ID assertion now uses the existing adapter heading `Evaluation`; it still checks the same recorded evaluation ID. Earlier pending native-check notes below are historical and superseded by this pass.

`td3_style_selfcheck(string(pwd),true)` passed in a desktop MATLAB session: draft editing/reset, camera persistence, speed changes while paused/playing, complete comparison details, wide/narrow resize and close while playing. It captured all six tabs on run 3 at 1280x860 plus the **actual visible Start confirmation**, then sent Escape to Cancel and checked that the run-ID list was unchanged. All seven `*-styled.png` images were visually inspected. The log is `docs/td3/evidence/app-ready/style-visual-check.log`; it ends `START_CONFIRM_CANCEL_PASS` and `STYLE_SELFCHECK_PASS figures=0 timers=0`. Screenshot export pauses only the app-owned polling timer for a stable saved snapshot. Run this capture check in desktop MATLAB, because `-batch` does not support blocking `uiconfirm`. No training, safe-stop request or evaluation was launched by these checks.

**Readiness pass, 12 Dec, native R2026a** (log: `docs/td3/evidence/app-ready/appshots.log`). checkcode: 0 messages on `td3_workstation.m`, `td3DataAdapter.m` and `td3_replay.m`. In a visible session on run 3: preset `p3-td3-300k-v2-lr3e-4-actorl2-0` loaded, name, budget and purpose edited in the draft table, Check draft + preflight passed every row, and Start reached its confirmation dialog, whose text is in the log. A test-only stand-in for `uiconfirm` (kept outside the repository) answered Cancel; the run count stayed at 33, so nothing launched. Observe played training episode 1360 at real time (step 60 after 3.01 s). Both app timers were deleted on close. `td3_gui_selfcheck(pwd,false)` passed, and `td3_replay_selfcheck` passed on run 3 episode 1360 and on evaluation case 201-001 of `td3-eval-20261212-144122-614`, which covers the greedy evaluation branch. No training or evaluation was started.

Pass 1's backend handoff reported native checkcode with zero messages, `td3_gui_selfcheck` PASS, all six tabs opening and zero remaining timers after close. Those results apply to pass 1, not this revision.

For pass 2, all six owned MATLAB files passed the installed standalone `mlint -id` with zero diagnostics; JSON assertions checked 35 unique settings, required help fields, logical monitor/default name and the 10/6/3 card counts. Preset values were checked against the recorded run specs. **MATLAB, runtime callbacks, graphics/transport and launch-stop-continuation were not run in this sandbox. No training or evaluation was started.**

The backend should run the exact nontraining checks in the handoff, including:

```matlab
startup; addpath('scripts/td3/gui');
td3_gui_selfcheck;
td3_replay_selfcheck("output/td3-dev-20261212-010204-655",20);
```

The GUI self-check covers inspected-option provenance, preset/spec preservation, invalid drafts, six tabs, Basic/Advanced, search, a real saved-trace load into the same window, run-switch cleanup and both app timers. Replay self-check compares poses/actions/reward-target errors with saved rows, tests reset/final frames, ensures embedded replay creates no figure/timer, and checks standalone cleanup. The original GUI/replay self-checks do not call Start, Stop, training, evaluation or final cases. The style self-check opens the actual Start confirmation and cancels it with Escape; it never confirms Start. Greedy evaluation replay still needs a saved development evaluation to exercise that branch.

A concurrent backend run in `docs/td3/evidence/native-20261212/gui-selfcheck-015124.log` failed while this pass was being written: blank `Reason` cells became MATLAB `<missing>` strings and broke the frame readout when scrubbing. The replay frame reader now normalizes missing reasons to empty text, and the replay self-check asserts that behavior. The changed files pass standalone analysis; a **post-fix native rerun is pending**. That log also reports a nonfatal Robotics `uistack` corner-coordinate-frame warning from `show` in uiaxes; embedded visual behavior still needs checking. No failed evidence was edited.
