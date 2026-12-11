# TD3 training speed and the ±0.01 rad limit (12 Dec 2026)

Claude measured everything below on Ahmed's laptop (i7-13700H, MATLAB R2026a Update 5, CPU only). Nothing here changed a safety check, a shared setting, SAC or the task. Ahmed decides whether any safety check gets cheaper; the team decides anything shared.

Raw numbers: `evidence/gate1/speed-profile.json` (from `scripts/td3/td3_profile_speed.m`), `evidence/gate1/tuned-vs-baseline.csv`, and the run folders named below.

## 1. Headline

- **There is no IK in training.** Cases are sampled in joint space and checked with forward kinematics. The env step is: clip to ±0.01 rad, joint-limit check, self-collision check, FK, reward.
- **The self-collision check is 90 % of every env step** (3.0 ms of 3.3 ms). The ±0.01 clip and the joint-limit check cost about 1 µs each.
- **Every reset re-checks the case's whole witness route** at 0.01 rad resolution: 138 collision checks, 0.53 s on average (3.1 s at worst) for stage-3 cases. A reset costs as much as about 160 env steps.
- **Learning takes over once the buffer is full enough.** MATLAB learns at the end of each episode, `floor(buffer/64)` minibatches, at most 100. At 100 learn calls an episode end costs 7–12 s (`dev-tuned-v1`) or 20–35 s (defaults run, cause in section 4). That's 4–20× the episode's own env time. From then on, **learning is 70–90 % of the wall time and the safety check 5–19 %**.
- **Case building** (`sampleCases`, the 0.01 rad route checks) took 21 s (stage 2) and 76 s (stage 3) per run, and up to 4.6 min under load. TD3 runs now cache the cases on disk (TD3-only, same checks, same cases), so a repeat run skips this.

## 2. Where one env step goes (`td3_profile_speed`, 400 states from the exploration policy)

| Piece | Time per call | Share of `taskStep` |
|---|---|---|
| Clip to ±0.01 rad | 0.9 µs | 0.03 % |
| Joint-limit check | 1.1 µs | 0.03 % |
| Self-collision check (`checkCollision`, skipped pairs as configured) | 3.00 ms | **90 %** |
| Forward kinematics (`pandaPose`) | 0.18 ms | 5 % |
| Observation | 1.6 µs | 0.05 % |
| Full `taskStep` (all of the above plus reward) | 3.33 ms | 100 % |
| Exploration `getAction` (outside `train`) | 0.71 ms | not in `taskStep` |
| Greedy `getAction` | 0.56 ms | not in `taskStep` |

## 3. Inside `train()` (stage-1 case, 2000 steps, R2026a defaults, profiler run)

| Part | Seconds | Share |
|---|---|---|
| Env steps (`taskStep`) | 6.60 | 44 % |
| Resets (route re-check) | 1.32 | 9 % |
| Action selection (estimate: steps × 0.71 ms) | 1.42 | 9 % |
| Learning plus MATLAB's loop (remainder; 61 learn calls) | 5.64 | 38 % |
| **Total** | **14.99** | **133 env steps/s** |

That is early training: the buffer was small, so episodes ended with 6 to 29 learn calls. About 0.09 s per learn call (minibatch 64, both critics, the actor every second call), loop overhead included.

## 4. Whole runs

All runs use seeds 31–33 and the stage split 0.20/0.30/0.50. Steps/s is the whole-run average: budget ÷ `state.json` `trainingSeconds` (time inside `train()`, learning included; case sampling between stages excluded). `state.json` `stepsPerSecond` is a live recent-window rate and is not used here. Stage times come from the `stage-start` and `stage-end` events, so they include learning.

| Run | Settings | Budget | Wall | Steps/s | Stage 1 / 2 / 3 time | Learn calls | Action saturation | Other MATLAB jobs at the same time |
|---|---|---|---|---|---|---|---|---|
| `td3-dev-20261212-002232-392` | defaults | 3,000 | 128 s | 112.5 | — | 148 | 97.6 % | none |
| `td3-dev-20261212-002906-604` | `dev-tuned-v1` | 3,000 | 100 s | 39.9 | 15 / 19 / 58 s | 233 | 1.8–6.8 % | none |
| `td3-dev-20261212-003049-887` | defaults | 30,000 | 1,870 s | 16.4 | 191 / 643 / 1,016 s | 6,551 | 97.5 % | Gate 2 tests from 00:51:44 (stage 3) |
| `td3-dev-20261212-010204-655` | `dev-tuned-v1` | 30,000 | 1,007 s | 30.8 | 224 / 267 / 496 s | 6,714 | 2.3 % in stage 1, then about 0 | Gate 2 tests until 01:06:42, SAC checks 01:07–01:15 |
| `td3-dev-20261212-011915-595` | `dev-tuned-v2-reward` (v1 + reward variant) | 30,000 | 1,575 s (1,254 s in `train()`) | 23.9 | 333 / 449 / 489 s | 6,761 | 0.55 % (3.6 % in stage 1, then about 0) | no other runs of ours; a one-off case-cache rebuild (cache key changed) added about 100–180 s between stages |

**Time per episode.** A 400-step episode costs about 1.7 s of env time (400 × 4 ms) plus a 0.5 s reset. Its episode-end learning costs:

| Learn calls at the episode end | Learning time, defaults run | Learning time, v1 run |
|---|---|---|
| up to 30 (buffer still small) | about 2–3 s | about 2–3 s |
| 100 (buffer ≥ 6,400) | 20–35 s (about **0.25–0.27 s per call**) | 7–12 s (about **0.10–0.11 s per call**) |

Per-call cost comes from the stage times less env and reset time, divided by the learn calls (stage 2: 643 s and 2,200 calls vs 267 s and 2,200 calls).

**The two learning costs differ by 2.5×, and the cause isn't isolated.** The defaults run's stage 2 had no other job of mine running, so overlap doesn't explain it. Candidates are other load on the laptop (browser, ChatGPT and other apps were open) and laptop thermal limits during the first long run. The network shapes and minibatch size are the same, so the arithmetic per call should be the same. The v2 run, alone on the machine, is the clean measurement.

**Safety-check share once learning runs.** The env step, which is 90 % safety check, takes 1.7 s of a 9–14 s episode in v1. That's **12–19 % safety** and 70–80 % learning. In the defaults run it was 5–8 %.

**Estimate for the Progress 3 run (300,000 steps).** At v1's 30 steps/s, about 2.8 h. At the defaults run's 13 steps/s, about 6.4 h. The v2 rate below refines this.

## 5. The ±0.01 rad limit: what it costs and the options

The 0.01 rad value is used in four places:

1. **The action bound** (`cfg.maxIncrement`, the actor's output scaling and the env's clip). Shared task setting.
2. **The per-step safety check.** One joint-limit and one collision check on the new joint vector, whatever the step size. Its cost doesn't depend on 0.01.
3. **`sampleCases`**: each candidate route is checked at every 0.01 rad along each segment.
4. **`taskReset`**: re-checks the whole witness route at 0.01 rad resolution, at every reset.

| Option | Safety cost | Time saved (measured basis) | Shared? |
|---|---|---|---|
| **A. Keep ±0.01 rad as it is** (recommended) | none | none | — |
| B. Loosen the bound (e.g. ±0.02) | the per-step check only sees the end of each larger jump, so a collision in between could be missed; task difficulty, `maxSteps` and every SAC/TD3 comparison change | episodes need about half the steps for the same motion, so roughly half the env time per motion. Learning time per episode stays the same | yes: shared task setting, needs the team and Ahmed, and SAC retrained |
| C. Check each case's witness route once and cache the result, instead of at every reset | **none**: the route and the case are fixed, so the re-check always gives the same answer | 0.53 s per stage-3 reset (mean): about 25 % of a 400-step episode's env time, and more for short episodes ending in a joint-limit or collision failure | yes: `taskReset` is shared env code, so the team must agree. Claude has not changed it |
| D. Cache the training cases on disk (done, TD3 only) | none: same `sampleCases`, same seeds, keyed by the shared-source hash | 20–76 s per stage per run (up to 4.6 min under load) | no |
| E. Cheaper collision check (e.g. a coarse bounding-volume pre-check before `checkCollision`) | none only if it is conservative and tested; a wrong pre-check would hide collisions | up to most of the 3 ms per step | yes: shared safety code. Not recommended before Progress 3 |

**Recommendation.** Keep ±0.01 rad (A). It is the task's action bound, and every result and the SAC comparison depend on it. Loosening it buys less than it seems, because once learning runs, the learner, not the env, sets the pace (section 4). The clean saving is C: same protection, about a quarter of the env time, but it is a shared env change for the team and Ahmed to approve. D is already in. The bigger TD3-only lever is learning cost (`MaxMiniBatchPerEpoch`, `LearningFrequency`), an agent setting that would need Ahmed's approval like the others.
