# Gate 1: TD3 smoke run, telemetry and learn counters (12 Dec 2026)

Claude ran every step below on Ahmed's laptop with native MATLAB R2026a (`matlab -batch`). Raw logs and copied run files are in `docs/td3/evidence/gate1/` (the `output/` folder is gitignored). Ahmed hasn't reviewed or accepted any of it.

## What Gate 1 delivers

| Piece | File | Status |
|---|---|---|
| Runner with custom stop, per-episode telemetry, learn counters | `scripts/td3/td3_train.m` | done |
| Run spec, validated and saved as `spec.mat` | `src/td3/td3RunSpec.m`, `scripts/td3/td3_run_spec.m` | done |
| Run state for the GUI (`state.json`, `unreadable` for a damaged file) | `scripts/td3/td3_run_state.m` | done |
| Run list, newest first by timestamp | `scripts/td3/td3_list_runs.m` | done |
| TD3-only option overrides (Ahmed's `dev-tuned-v1` set) | `src/td3/td3ApplyOverrides.m` | done |
| Speed profile | `scripts/td3/td3_profile_speed.m`, `docs/td3/SPEED.md` | done |
| Telemetry check | `tests/td3/checkTD3Telemetry.m` | passes |

## 1. The 600-step smoke run never learns, by design of MATLAB's TD3

With `LearningFrequency = -1`, MATLAB learns once at the end of each episode, and not after the last episode of a `train()` call when that episode is cut by the stop rule. A 600-step smoke run is stage 1 = 120 steps, stage 2 = 180, stage 3 = 300, so each stage is one cut episode, and no learning happens at all.

Evidence, `smoke-equivalence.log`: the policies of three smoke runs have the same 93,577 weights as a freshly built `makeTD3` agent with the same seed:

| Compared | Equal |
|---|---|
| `train_agent("td3","smoke")` vs `td3_train` smoke, telemetry off | 1 |
| `train_agent` smoke vs `td3_train` smoke, telemetry on | 1 |
| `train_agent` smoke vs fresh untrained agent | 1 |
| 3000-step dev run vs fresh agent | 0 (max gap 0.322) |

So the smoke run is a plumbing check only. It proves that `td3_train` and `train_agent` build the same agent and that telemetry doesn't change it, not that TD3 learns. The shortest run that learns is the 3000-step dev run.

## 2. Learn counters

`rlDataLogger`'s `AgentLearnFinishedFcn` gives `AgentLearnCount` and the gradient-step counts, but they **restart at every `train()` call** (one per stage). `td3_train` keeps a running base (`learnBase`), so `learning.csv` and `state.json` show totals over the whole run.

Evidence, dev run `td3-dev-20261212-002232-392` (`dev-baseline-3000/`), baseline defaults, 3000 steps:

| Item | Value |
|---|---|
| Learn calls per episode | 6, 0, 15, 21, 0, 29, 35, 42, 0 (total 148) |
| Critic / actor gradient steps | 296 / 74 (2 critics; actor and targets every 2nd learn call) |
| Episodes | 9: 6 timeouts, 3 truncated by the stage budget, 0 successes |
| Checkpoints | at 600, 1000, 1500, 2300, 3000 |
| `checkTD3Telemetry` | passed: "9 episodes, 148 learn calls, files consistent" |

The 0s are the truncated stage-end episodes, as explained in section 1. The per-episode counts equal `floor(buffer/64)` up to MATLAB's cap of 100 minibatches per learn call.

## 3. Warm-up limitation (honest statement)

- **Baseline defaults** (`NumWarmStartSteps = 64`, buffer 10,000): learning starts after the first episode. But exploration noise std 0.316 rad against a ±0.01 rad action bound saturates **about 97.5%** of actions (Gate 0 finding 1), so early data is bang-bang.
- **`dev-tuned-v1`** (Ahmed approved via Helios): `NumWarmStartSteps = 2000`, so no learning happens before global step 2000. In the 3000-step tuned run, learning began at episode 15 (global step 2019, first call 31 minibatches). Saturation falls to about **2%**.
- Any run shorter than about 2400 steps (stage 1 + one episode past 2000) cannot show tuned learning. The GUI should say so.

## 4. Shared-source fingerprint

`sharedSourceFingerprint` hashes `src/robot`, `src/env`, `sampleCases` and `train_agent.m`. Gate 2 needed one minimal edit to `train_agent.m` (see `GATE2.md`), so the fingerprint changed:

- Gate 0: `1140e635af0ddda6f4fef38007a9ed12488067b31b84c38f490bc8daa8855716`
- now: `9c5c60ed12891f78ed0ac10d59ce8ae770a8ae41f4878bf6eb3ac827fcf9b2b0`

The case cache rebuilt once (about 40–55 s between stages in the first dev run), as designed.

## 5. Regression and lint

`gate1-checks.log` (`g2b`):
- `checkAgentInterfaces(cfg)`, `checkRobotSetup(cfg)`, `checkRunEvidence` all pass ("Cache checks passed: reuse, settings change, file damage and stale source.", `REGRESSION ok`).
- `checkTD3Telemetry()` passed.
- `checkcode` on every TD3 file: no findings.

SAC is unchanged: see `GATE2.md`, section 6.

## 6. Throughput

See `SPEED.md`. In short: about 250 env steps/s without learning (env step 3.3 ms plus action 0.7 ms); the safety check is 90% of a bare env step; once the buffer is full, the learner takes about 90% of wall time.

## Evidence files

| File | What |
|---|---|
| `smoke-equivalence.log` | weight equality of smoke runs, first dev run |
| `smoke-600/` | smoke run files |
| `dev-baseline-3000/` | 3000-step dev run with defaults |
| `dev-tuned-3000/` | 3000-step dev run with `dev-tuned-v1` |
| `gate1-checks.log` | regressions, telemetry check |
| `speed-profile.json` | per-step and per-reset timing |
| `gate1-profile-gate2-first-try.log` | profile run, first Gate 2 attempt |
| `tuned-vs-baseline.csv`, `tuned-vs-baseline-30k.png` | 30k comparison (`SPEED.md` section 5) |
