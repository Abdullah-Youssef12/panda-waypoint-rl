# Gate 2: checkpoints, safe stop, resume and warm-start (12 Dec 2026)

Claude ran every step below on Ahmed's laptop with native MATLAB R2026a. Raw log: `docs/td3/evidence/gate2/gate2-checks.log`, with its script `gate2-checks.m`; copied run files are in the same folder. Ahmed hasn't reviewed or accepted any of it.

## What Gate 2 delivers

| Piece | File | Status |
|---|---|---|
| Checkpoints: periodic, stage-end, stop; written to `.partial`, then renamed; listed in `manifest.json` | `scripts/td3/td3_train.m` | done |
| Checkpoint list | `scripts/td3/td3_checkpoints.m` | done |
| Checkpoint loader that refuses damaged or half-written files | `src/td3/td3LoadCheckpoint.m` | done |
| Background launch and stop request | `scripts/td3/td3_launch.m`, `scripts/td3/td3_request_stop.m` | done |
| Resume or warm-start from a checkpoint (`spec.resumeFrom`) | `scripts/td3/td3_train.m`, `td3_run_spec.m` | done, with one limitation (section 3) |
| Agent kept when `train_agent` stops short of a stage budget | `scripts/training/train_agent.m` (+4 lines) | done, SAC weights unchanged (section 6) |
| Checks | `tests/td3/checkTD3Checkpoints.m`, `tests/td3/checkTD3Telemetry.m` | pass |

## 1. Checkpoints and reload

A checkpoint holds the agent saved with `InfoToSave` all true (experience buffer, optimiser, policy state, targets), the run counters, the RNG state and the stage position.

- **Reload:** `ckpt-0000600` of `td3-dev-20261212-002232-392` reloads with the 600-transition buffer and global step 600 (`RESUMECHECK done, buffer 600`).
- **Refusals:** a corrupt `agent.mat` and a `.partial` folder are both refused with an error, never loaded.

## 2. Safe stop is never mistaken for completion

Run `td3-dev-20261212-010038-519` (`gate2-stop`, budget 6000) was started with `td3_launch` as a separate MATLAB process, then stopped with `td3_request_stop` (`stopped-1620/`):

| Check | Result |
|---|---|
| Status before the stop | `running`, 1600 steps after 151 s |
| Status after the stop | **`stopped`**, never `completed`; message "Stopped in stage 2 at global step 1620" |
| Stop latency (request file written → status `stopped`) | 10.1 s; the request is honoured at the next env step, mid-episode |
| Checkpoint | `ckpt-0001620` (kind `stop`), verified; `manifest.json` `latest` = `ckpt-0001620` |
| `policy.mat` | **not written** (only a completed run writes one) |
| Worker | pid 49232 exited by itself and removed `run.lock`; still alive 5 s after `stopped` while MATLAB shut down |

## 3. Resume against the uninterrupted run

`checkTD3Checkpoints` resumed the 3000-step dev run `td3-dev-20261212-002232-392` from each of its checkpoints and compared the result with the run that wasn't interrupted:

| From | Kind | Max weight gap | Max return gap |
|---|---|---|---|
| `ckpt-0000600` (stage end) | resume | 0 | 0 |
| `ckpt-0001000` (periodic, mid-stage) | resume | 0.166 | 0.164 |
| `ckpt-0001500` (stage end) | resume | 0 | 0 |
| `ckpt-0002300` (periodic, mid-stage) | resume | 4.8e-8 | 7e-9 |

All four resumed runs finish the budget, their episode numbers continue from the checkpoint, and `learning.csv` rows line up with `episodes.csv`.

**Limitation, not a pass.** A resume from a stage end is exact. A resume from mid-stage can differ, because the rest of the stage is a new `train()` call and MATLAB restarts its own learn counter. TD3 updates the actor and targets on every 2nd learn call, so the phase is right only if the stage had done an even number of learn calls by the checkpoint. At `ckpt-0001000` it had done 15 (odd), so the phase shifts; at `ckpt-0002300` it had done 64 (even), and only float rounding is left. The backend can't reach MATLAB's internal counter, so `run.json` lists this under `resume.missing`. For exact reproduction, resume from a stage-end checkpoint.

**Resume from the stop.** `td3_run_spec(stoppedRun)` + `resumeFrom = ckpt-0001620` gave `td3-dev-20261212-010326-839` (`resumed-from-stop/`): `kind = resume`, starts at stage 2, step 420 of 1800, episode 6, and ends `completed` at 6000 steps. `resume.missing` also says that the episode cut by the stop was stored as terminal.

## 4. Warm-start is labelled honestly

A spec that differs from the checkpoint's run in mode, budget or overrides doesn't resume: it **warm-starts**. Weights, buffer and optimiser are kept, while counters, curriculum and stage budgets restart at stage 1. Run `td3-dev-20261212-005911-993` (`warm-start/`), from `ckpt-0003000` of a 3000-step run with a new 1200-step budget, is labelled `kind = warm-start`, and `missing` says "counters, curriculum and stage budgets restart at stage 1" and "settings differ … in mode, budget or overrides".

## 5. Telemetry after Gate 2

`checkTD3Telemetry()` over all runs passed after the Gate 2 runs, and `td3_list_runs` listed them newest first, including the damaged old smoke run as `unreadable` and the `train_agent` folder as `train_agent`.

## 6. `train_agent.m` edit and SAC

The shared runner asserts that every stage uses exactly its budget. Before this edit, a failing assert lost the partly trained agent. The edit adds 4 lines before the assert to save `stopped-agent.mat` when the count is short. **The assert itself is unchanged**, so no check is weakened. This edit changes the shared-source fingerprint (see `GATE1.md`).

**SAC is unchanged, checked by weights** (`sac-unchanged.log`, `sac-learns-check.log`):

| Run | Result |
|---|---|
| SAC smoke with the edited `train_agent` | `output/sac-smoke-20261212-001918-918`, completed, 147.8 s |
| SAC smoke with `train_agent` from HEAD (`git show HEAD:`, put first on the path) | `output/sac-smoke-20261212-010709-865`, completed, 192.6 s |
| Final SAC weights, edited vs HEAD | **identical, all 94,480 parameters** |
| Edited-run weights vs a freshly built SAC agent | differ (max gap 0.0705) |

The last row shows that the SAC smoke run does update its weights (unlike TD3's, see `GATE1.md`), so the equality is a real check of identical training, not of two untrained agents.

## Evidence files (`docs/td3/evidence/gate2/`)

| File | What |
|---|---|
| `gate2-checks.m`, `gate2-checks.log` | reload, refusals, resume table, warm-start, launch, stop, resume from stop, telemetry, run list |
| `stopped-1620/` | the stopped run, including `worker.log` |
| `resumed-from-stop/` | the run resumed from `ckpt-0001620` |
| `warm-start/` | the warm-started run |
| `sac-unchanged.m`, `sac-unchanged.log` | SAC with HEAD `train_agent`, weight comparison |
| `sac-learns-check.m`, `sac-learns-check.log` | SAC smoke vs fresh SAC agent |
