# Run 5 app check — Hephaestus to Helios/backend

13 December 2026. Base HEAD: `eca8d41`. **No new commit; no push.** Only GUI files changed. No training, evaluation, Start or Stop was invoked.

The requested destination is `../notes/td3-workstation-20261211/handoffs/20261213-run5-appcheck.md`. That directory is outside this session's writable roots. This handoff is saved in the TEAM.md fallback location; Helios should copy it to the requested notes directory.

## Results

PASS below means the saved files and owning display/callback paths were checked. Native results are separately marked FAIL because verification could not run, **not because a GUI defect was demonstrated**. This is not a native app acceptance pass.

| Item | Saved data / source | Native app result |
| --- | --- | --- |
| 1. Run 5 list, curves, StartWaypoint mix, stopped status | **PASS.** Run schema/mode are accepted by the selector. `state.json` says `stopped`, stage 3, 200,360 / 300,000 steps; message is “Stopped in stage 3 at global step 200360”. All 1,436 episode returns are finite, final GlobalStep is 200360, and learning.csv contains 1,436 learner rows. StartWaypoint counts: W1 = 841, W3 = 314, W4 = 281. Adapter retains the StartWaypoint column after Episode; Train plots recorded GlobalStep/Return, displays learning rows and the exact stop message/metrics. Header status stays `stopped` because only active states can become `interrupted`. | **FAIL — blocked/unverified:** window, plotted points and clipping could not be checked natively. |
| 2. Evaluation 10/10 and case replay | **PASS.** `td3-eval-20261213-000840-789` belongs to run 5, checkpoint `ckpt-0200360`; ten TD3 case rows all succeed, with 40 total waypoints. All ten trace CSVs have the replay-required numeric fields, finite values, final Completed=4 and Done=1. Eval uses seed 201; replay reads saved `cases.mat` and traces only. `td3CodeChanged=true` is now shown explicitly in the evaluation table and benchmark text. | **FAIL — blocked/unverified:** all ten case renders and transport still need the native checker below. |
| 3. Continue offers final checkpoint | **PASS.** Manifest latest is verified stop checkpoint `ckpt-0200360`, at step 200360. Its agent file exists and matches the recorded 43,365,047 bytes. There is no policy.mat. The app selects the last verified manifest checkpoint on initial selection and enables Prepare checkpoint continuation; the callback copies the saved spec/variant and sets resumeFrom to that checkpoint in a draft. It does not launch. Continue is nonexact for a stop checkpoint, with preflight still required before an explicit Start. | **FAIL — blocked/unverified:** dropdown selection and draft callback need native execution. |
| 4. Barrier variant text | **PASS.** Saved spec has limitBarrier `[0.5, 0.3]`; run/evaluation summaries both include “joint-limit barrier 0.5 within 0.3 rad”. Configure and Train use the saved canonical summary, and the continuation draft preserves the variant. Run 5's barrier.csv has 1,436 headerless three-field rows; the GUI never reads this optional log, so it cannot consume its first row as a header or lose an episode from the displayed curves. | **FAIL — blocked/unverified:** full wrapped label visibility needs a native visual check. |

## Changes

- `scripts/td3/gui/td3DataAdapter.m`: evaluation `TD3Code` provenance column and matching benchmark provenance line; replaces stale run-4-only benchmark wording with selected-run / actual-checkpoint wording. Missing identity remains “not recorded”, not assumed equal. Frozen case/config/source matching is kept separate from TD3 code identity.
- `scripts/td3/gui/td3_workstation.m`: Compare & Tune and Evaluate notes now refer to the selected run rather than incorrectly labeling run 5 as run 4.
- `scripts/td3/gui/td3_run5_selfcheck.m`: read-only regression for all four items. Checks the actual plotted episode points, all ten evaluation case replays, short-episode replay, final checkpoint selection, barrier text and continuation **draft**. It also runs all GUI/replay `checkcode` checks and existing GUI/style/replay self-checks. It never invokes Start, Stop, training, evaluation or preflight. `td3_style_selfcheck(root,false)` deliberately skips Start confirmation capture.
- `scripts/td3/td3_replay.m` needs no change for these files.

## Checks actually run

- **PASS:** Python standard-library assertions over state/run/eval JSON, checkpoint manifest and file size, episode/learner CSVs, StartWaypoint distribution, all ten evaluation trace numeric columns and terminal rows, and headerless barrier.csv row count. No rollout or agent execution.
- **PASS:** installed R2026a `bin/win64/mlint.exe -id` on all ten GUI/replay `.m` files, including the new self-check: 0 diagnostic messages, exit 0. Evidence: `20261213-run5-mlint.log` beside this handoff. The MATLAB `checkcode` wrapper itself was **not run**.
- **PASS:** `git diff --check` on GUI changes (only normal LF/CRLF conversion warnings).
- **FAIL — startup blocked:** normal R2026a `matlab.exe -wait -batch "disp('RUN5_MATLAB_AVAILABLE')"` exits 1 before running MATLAB code: `Fatal Startup Error`, `System Error: File system inconsistency`. No app, native self-check, screenshot or figure/timer cleanup result is claimed. No sandbox workaround was attempted.

## Required native follow-up before calling this app-ready

From the repository root in the backend's native MATLAB-capable session:

```powershell
& 'C:/Program Files/MATLAB/R2026a/bin/matlab.exe' -wait -logfile 'scripts/td3/gui/handoffs/20261213-run5-native.log' -batch "startup; addpath('scripts/td3/gui'); td3_run5_selfcheck(pwd)"
```

Expected: `RUN5_CHECKCODE_PASS`, `TD3_GUI_SELFCHECK_PASS`, `STYLE_SELFCHECK_PASS`, replay self-check PASS markers, ten `RUN5_CASE_REPLAY_PASS` lines, and final `RUN5_APPCHECK_PASS figures=0 timers=0`. The assertions execute against existing saved data only. Visually open run 5 at normal window size and inspect Configure, Train/Return, Train/Episodes, Observe and Evaluate; especially the added barrier summary wrapping and provenance column. The no-header barrier log is intentionally not charted. Stage only the three code paths above if the backend commits after native review; handoff logs remain local.

The run 5 evaluation's TD3 digest differs from training. Helios attributes this to `eca8d41`, which adds headers to future barrier logs; the GUI reports the recorded difference without claiming code equivalence or invalidating the saved 10/10 result.
