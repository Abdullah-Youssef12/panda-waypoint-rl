# Progress 4 protocol

Written 26 December 2026, before any pilot result. The settings are the team's provisional choices. No course template or final configuration was supplied.

## Shared by SAC and TD3

- **Task:** four ordered waypoints, 2 cm tolerance, ten 0.05 s hold intervals, 400 steps, ±0.01 rad per joint per step. No action filter for any controller.
- **Reward per safe step:** 50 × distance reduction (m) + 0.05 per hold interval + 10 per waypoint + 8 on success − 0.01 × squared increment change − 0.01 − 4 on timeout − joint-limit cost. An unsafe move gives −12 alone.
- **Joint-limit cost:** 0.5 × Σ max(0, 1 − d/0.3)², where d is each joint's distance in rad to its nearer limit.
- **Origin of these weights:** TD3 run 5. This favours TD3's tuning history and must be stated in the report. The joint-limit cost is a preference, not policy-invariant shaping.
- **Budget:** 300,000 steps per agent, split 60,000 / 90,000 / 150,000. Stage seeds 31, 32, 33. Agent seed 401.
- **Learner:** `cfg.learner` in `config/projectConfig.m`. One critic update per environment step for both.

| Stage | Starts at waypoint | Leg length | Routes in bank |
|---|---|---|---:|
| 1 | 4 | 2.2–3.2 cm | 1,000 |
| 2 | 3 | 3.2–7.5 cm | 500 |
| 3 | 1 (60%), 3 (20%), 4 (20%) | 6–16.5 cm | 500 |

Every stage ends after waypoint 4, so the terminal rule never changes and replay stays valid between stages. Both agents use the same saved banks and the same reset order.

## Pilot rule

Four pilots, 30,000 Stage 1 steps each, agent seed 451, route seed 1031. Their steps are reported separately from the 300,000.

| Agent | Option A | Option B |
|---|---|---|
| SAC | automatic entropy, target −7 | fixed entropy weight 0.04 |
| TD3 | exploration noise 0.3 decaying to 0.1 | constant 0.1 |

Score the final 30,000-step policy without exploration on 40 one-target development starts (seed 1131). Choose by most successes, then fewest safety violations, then most holds, then lowest mean final error. If neither option for an agent completes any target, stop and review before a long run.

## Checkpoint rule

Policies are saved at the first reset after each 10,000 steps, and at each stage end. Candidates are those from 250,000 steps onward. Each runs 50 full development routes (seed 101). Choose by success, then violations, then holds, then mean final error, then the earlier policy.

## Sealed test

Seed 301 stays unused until both policies, the IK controller and the shared source are hashed in `output/freeze.json`, and Abdullah releases it by approving the configuration. It then runs once: 30 routes, three controllers, 90 records.

## Pilot results, 26 December 2026

One agent seed (451) per option. Greedy policy at 30,000 steps on 40 one-target routes.

| Option | Success | Violations | Mean final error | Target alignment* |
|---|---:|---:|---:|---:|
| SAC, fixed entropy 0.04 | 40/40 | 0 | 0.75 cm | 0.86 |
| SAC, automatic entropy | 0/40 | 1 | 16.9 cm | 0.01 |
| TD3, noise 0.3 decaying to 0.1 | 6/40 | 1 | 13.6 cm | 0.50 |
| TD3, constant noise 0.1 | 4/40 | 0 | 7.2 cm | 0.23 |

*Mean cosine between the first tool movement and the target direction, for six directions from 20 starts. 1 is straight at the target. This diagnostic was added after seeing the scores.

The success rule selects fixed entropy for SAC and decaying noise for TD3. The written gate asked only for one completed target, which TD3 passes. The approved plan asked for an agent that follows targets, which TD3 does not yet do reliably. The long runs are therefore on hold for Abdullah's decision. The Stage 2 check has not run.

## Extended pilot, approved by Abdullah on 26 December 2026

Written before the run. SAC uses fixed entropy 0.04 and TD3 uses decaying noise. Each gets 60,000 Stage 1 steps, then 15,000 Stage 2 steps, from scratch. Agent seed 451, route seeds 1031 and 1032, 500 routes per stage. These 75,000 steps per agent are reported separately from the 300,000.

**Pass mark for each agent.** The final 75,000-step policy, without exploration, must meet both conditions:

1. It completes at least 20 of 40 one-target routes (seed 1131), or at least 40 of 80 targets on 40 two-target routes (seed 1231).
2. Its target alignment is at least 0.5.

If both agents pass, the 300,000-step runs start with these settings. If one fails, no long run starts.

The run folders are named `main-451` because they use the trainer's staged mode. They are pilots, and the evaluator rejects them because their configuration differs.

### Extended pilot result: SAC passed, TD3 failed, no long run started

Success is out of 40 routes. Holds are out of 80 targets.

| Agent | Step | One-target | Two-target | Holds | Unsafe (one/two-target) | Aim |
|---|---:|---:|---:|---:|---:|---:|
| SAC | 60,000 | 40 | 40 | 80 | 0/0 | 0.94 |
| SAC | 70,022 | 40 | 40 | 80 | 0/0 | 0.87 |
| SAC | 75,000 | 28 | 35 | 74 | 0/0 | 0.95 |
| TD3 | 60,000 | 1 | 0 | 0 | 6/3 | 0.06 |
| TD3 | 70,058 | 36 | 38 | 78 | 0/0 | 0.38 |
| TD3 | 75,000 | 22 | 25 | 59 | 0/0 | 0.17 |

The final TD3 policy met condition 1 and missed condition 2. The earlier 70,058-step policy also missed condition 2.

Checks made after the result, on the saved policies only:

- **The aim measure is not the reason for the failure.** On the routes' real targets, TD3 scores 0.29 at 75,000 steps and SAC 0.92.
- **TD3 swings between checkpoints.** At 60,000 steps it failed 24 of 24 routes under every tested clock and noise setting, although 92% of training episodes in the preceding 5,000 steps succeeded.
- **Both final policies depend on the clock.** With a fresh clock (elapsed 0), both complete 40 of 40 one-target routes. With the varied clocks used for scoring, SAC completes 28 and TD3 22. TD3 completes 13 of 24 at elapsed 120.

These checks describe one seed per agent. They do not prove the cause of the swings.

## Repeat of the extended pilot with batch size 256, approved by Abdullah on 27 December 2026

Written before the run. The mini-batch size changes from 64 to 256 for both agents. Everything else stays the same: 60,000 Stage 1 steps and 15,000 Stage 2 steps from scratch, agent seed 451, route seeds 1031 and 1032, the same scoring routes and the same two-condition pass mark on the final 75,000-step policy.

Clock dependence is also reported, as one-target success at elapsed 0 and 120. It is not part of the pass mark. No 300,000-step run starts from this approval, whatever the result.

These 75,000 steps per agent are extra pilot training and are reported separately. The choice of 256 was made after seeing the batch-64 result on the same scoring routes, so those routes are development data.

### Batch-256 result: SAC passed, TD3 failed

Success is out of 40 routes. Holds are out of 80 targets.

| Agent | Step | One-target | Two-target | Holds | Unsafe (one/two-target) | Aim |
|---|---:|---:|---:|---:|---:|---:|
| SAC | 60,000 | 30 | 21 | 51 | 0/0 | 0.72 |
| SAC | 70,047 | 23 | 8 | 26 | 0/0 | 0.66 |
| SAC | 75,000 | 28 | 11 | 31 | 0/0 | 0.64 |
| TD3 | 60,000 | 9 | 1 | 6 | 9/34 | 0.34 |
| TD3 | 70,249 | 3 | 0 | 4 | 17/34 | 0.01 |
| TD3 | 75,000 | 23 | 4 | 10 | 7/23 | 0.16 |

TD3 met condition 1 through its one-target score and missed condition 2. Batch 256 did not fix TD3 here, and both final policies reached fewer two-target holds than with batch 64 (SAC 31 against 74, TD3 10 against 59). This is one seed per setting, so it does not show that 256 is worse in general. `projectConfig` still uses 64.

Clock checks on the final policies, one-target, 24 routes. "Floor" means the policy was shown a time-remaining value of at least 0.75, with no retraining.

| Policy | Elapsed 0 | Elapsed 120 | Elapsed 160 | Elapsed 160 with floor |
|---|---:|---:|---:|---:|
| SAC, batch 64 | - | - | 15 | 24 |
| TD3, batch 64 | 24 | 13 | 14 | 16 |
| SAC, batch 256 | 11 | 12 | 15 | 12 |
| TD3, batch 256 | 16 | 11 | 13 | 3 |

The clock input explains the late-start failures of the batch-64 SAC policy. It does not explain TD3's.

Differences found from TD3 run 5, which did learn: its time-remaining input was held at 0.75 or above in training and evaluation; it learned at episode ends with at most 100 mini-batches, so it made fewer updates per step; and 60% of its episodes were full routes from the first stage. Its last-50 training success was 18% at 60,000 steps and 94% at 150,000, so a 75,000-step gate may be too early for TD3.

### Failure analysis, 27 December 2026 (saved 75,000-step policies, no training)

Traces cover 40 one-target and 40 two-target scoring routes per controller. All of these are development routes.

- **The environment is solvable.** IK completes 80 of 80 of the same routes through the same step function.
- **Where trials fail.** SAC batch 64: all 17 failures are timeouts that reached 2 cm, ended within 4 cm and lost the hold. TD3 batch 64: all 33 failures are timeouts that ended within 4 cm, 13 of them without reaching 2 cm. TD3 spent 14,378 steps in the 2-4 cm band, where its mean aim was about 0.11. Batch 256: SAC drifts away (41 timeouts); TD3 has 30 self-collisions and 23 timeouts. No joint-limit endings.
- **Clock input.** Same routes and starts, elapsed 160, with only the displayed time remaining held fixed. SAC batch 64 completes 48 of 48 (24 one-target, 24 two-target) at 1.00, 0.90 and 0.75, and 0 of 48 at 0.50 and 0.25. With the true clock it completes 19 of 48. TD3 batch 64 does not recover: 27 of 48 with the true clock, and 13, 19 and 17 at 1.00, 0.90 and 0.75.
- **Reward ranking is correct.** Discounted value from inside 2 cm with 200 steps left: finish the hold 16.8, hover and leave on every ninth step 2.1, sit just outside -1.4, crash -12. The joint-limit cost is almost never active (total 2.2 over 80 trials at most).
- **Reward guidance for holding is weak.** A hold step pays 0.05, and the 18 points arrive only on the tenth consecutive step. SAC's entropy bonus is about 0.09 per step inside 2 cm, more than the hold reward. It narrows the gap (finish 17.7, hover 10.1) but does not reverse it.
- **TD3's critic is wrong near the target.** Outside 2 cm, SAC batch 64's critic rates the IK action above its own in 95% of steps. TD3's does so in 37% (batch 64) and 14% (batch 256). TD3 batch 256 values the last hold step at 24.1, although about 18 is the most it can earn.

An IK action is a reference for direction, not proof of the best action.

Full clock sweep for the other three policies (SAC batch 256, TD3 batch 64, TD3 batch 256; "NaN" is the true clock):

```text
policy 2
clock shown  NaN: one-target 15/24, two-target 5/24, unsafe 0/48
clock shown 1.00: one-target 16/24, two-target 2/24, unsafe 0/48
clock shown 0.90: one-target 13/24, two-target 2/24, unsafe 0/48
clock shown 0.75: one-target 12/24, two-target 3/24, unsafe 0/48
clock shown 0.50: one-target 18/24, two-target 4/24, unsafe 0/48
clock shown 0.25: one-target 0/24, two-target 0/24, unsafe 6/48
policy 3
clock shown  NaN: one-target 14/24, two-target 13/24, unsafe 0/48
clock shown 1.00: one-target 13/24, two-target 0/24, unsafe 26/48
clock shown 0.90: one-target 18/24, two-target 1/24, unsafe 6/48
clock shown 0.75: one-target 16/24, two-target 1/24, unsafe 0/48
clock shown 0.50: one-target 13/24, two-target 0/24, unsafe 0/48
clock shown 0.25: one-target 14/24, two-target 3/24, unsafe 0/48
policy 4
clock shown  NaN: one-target 13/24, two-target 2/24, unsafe 10/48
clock shown 1.00: one-target 4/24, two-target 0/24, unsafe 9/48
clock shown 0.90: one-target 4/24, two-target 0/24, unsafe 13/48
clock shown 0.75: one-target 3/24, two-target 2/24, unsafe 17/48
clock shown 0.50: one-target 13/24, two-target 3/24, unsafe 11/48
clock shown 0.25: one-target 18/24, two-target 2/24, unsafe 2/48
```

## Clock limit and 150,000-step pilot, approved by Abdullah on 27 December 2026

Written before the run.

**Shared change.** The time-remaining input is held at 0.75 or above (`cfg.clockFloor`) for both agents, in training and evaluation. The true 400-step limit, the timeout penalty and the reward do not change. IK does not use this input. The report must state that a policy cannot see how much time is left after step 100. The idea and the value 0.75 come from TD3 run 5. A true-clock alternative with more late starts was offered, and Abdullah chose the limit.

**Run.** Both agents train from scratch for 60,000 Stage 1 steps and 90,000 Stage 2 steps, with batch size 64, agent seed 451, route seeds 1031 and 1032 and 500 routes per stage. SAC uses fixed entropy 0.04 and TD3 uses decaying noise.

**Pass mark, unchanged, applied to the final 150,000-step policy of each agent.** Both conditions are required:

1. At least 20 of 40 one-target routes (seed 1131), or at least 40 of 80 targets on 40 two-target routes (seed 1231).
2. Target alignment of at least 0.5.

Checkpoints from 120,000 steps are also scored, to show stability. They do not decide the result. No 300,000-step run starts without Abdullah's go-ahead. These steps are reported separately from the 300,000.

### 150,000-step pilot result: both agents passed

Success is out of 40 routes, holds out of 80 targets. No scored trial ended unsafely.

| Agent | Step | One-target | Two-target | Holds | Aim |
|---|---:|---:|---:|---:|---:|
| SAC | 120,022 | 40 | 40 | 80 | 0.90 |
| SAC | 130,042 | 40 | 40 | 80 | 0.86 |
| SAC | 140,002 | 40 | 40 | 80 | 0.80 |
| **SAC** | **150,000** | **40** | **40** | **80** | **0.80** |
| TD3 | 120,340 | 28 | 14 | 47 | 0.42 |
| TD3 | 130,014 | 37 | 20 | 56 | 0.41 |
| TD3 | 140,009 | 40 | 38 | 76 | 0.65 |
| **TD3** | **150,000** | **40** | **36** | **75** | **0.65** |

Both final policies also complete 24 of 24 one-target routes at elapsed 0 and at elapsed 120, with and without 0.1 exploration noise.

Training success in the last 10,000 steps was 100% for SAC and 96% for TD3. TD3 stayed below 70% until about 120,000 steps, so a 75,000-step gate was too early for it. Training took 5,468 s for SAC and 4,663 s for TD3, side by side at 3 threads each.

The clock limit and the longer training changed together for the final result, so this pilot cannot say how much each one helped. It is one seed per agent. Stage 3, the full four-waypoint route, has not been tested in any pilot.

## Main runs: settings locked, approved by Abdullah on 27 December 2026

Written before the runs. `config/projectConfig.m` is used as it stands (SHA-256 `6156dec16d52712e54393f4f51f6cce88bb9853737c2b6489d515a57975487ad`). Each run also saves its full configuration and the shared source fingerprint in `metadata.json`.

- **Budget:** 300,000 steps per agent (60,000 / 90,000 / 150,000), from scratch, with an empty replay buffer. No pilot weights or experience are reused.
- **Seeds:** agent 401, routes 31, 32 and 33.
- **Locked choices:** batch 64, SAC fixed entropy 0.04, TD3 noise 0.3 decaying to 0.1, time-remaining input held at 0.75 or above, reward unchanged.
- **Hardware use:** both agents train side by side on this laptop with 3 threads each.
- **After training:** the checkpoint rule above, unchanged. Both runs are reported whatever the result.

The instructor has not confirmed the 300,000-step budget. If it changes, both runs must be repeated. Seed 301 stays sealed.

### Main run result, 27 December 2026

Both runs used exactly 300,000 steps with the locked configuration. Training took 10,275 s for SAC and 9,172 s for TD3, side by side at 3 threads each. Each run stored three forced episode ends, one per stage.

Checkpoint scores, 50 full four-waypoint routes (seed 101), no exploration:

| Agent | Step | Success | Violations | Holds of 200 | Mean final error |
|---|---:|---:|---:|---:|---:|
| SAC | 250,048 | 50 | 0 | 200 | 0.54 cm |
| SAC | 260,005 | 50 | 0 | 200 | 0.87 cm |
| SAC | 270,004 | 50 | 0 | 200 | 0.94 cm |
| **SAC** | **280,097** | **50** | **0** | **200** | **0.48 cm** |
| SAC | 290,084 | 50 | 0 | 200 | 0.94 cm |
| SAC | 300,000 | 50 | 0 | 200 | 0.61 cm |
| TD3 | 250,313 | 1 | 22 | 4 | 26.11 cm |
| TD3 | 260,006 | 44 | 1 | 179 | 1.77 cm |
| TD3 | 270,098 | 12 | 10 | 59 | 4.58 cm |
| TD3 | 280,109 | 13 | 0 | 159 | 2.21 cm |
| TD3 | 290,119 | 41 | 0 | 182 | 2.80 cm |
| **TD3** | **300,000** | **49** | **0** | **199** | **1.28 cm** |

The rule selects the bold policies. SAC is stable across all six checkpoints. TD3 is not: neighbouring checkpoints range from 1 to 49 successes, and only the last one is strong. The seed-101 scores of the selected policies are optimistic because they were used for selection.

Rehearsal on 10 routes (seed 201), mean and SD:

| Metric | SAC | TD3 | IK |
|---|---:|---:|---:|
| Success | 10/10 | 9/10 | 10/10 |
| Final error (mm) | 5.0 (1.6) | 13.5 (6.9) | 1.7 (1.7) |
| Simulated time (s) | 4.74 (0.37) | 7.73 (5.11) | 4.13 (0.35) |
| Squared action change (rad²) | 0.0023 (0.0002) | 0.0304 (0.0487) | 0.0038 (0.0002) |
| Decision time (ms) | 2.11 (0.13) | 1.56 (0.08) | 1.78 (0.25) |

There were no violations. TD3's failure (201-001) is a timeout at waypoint 4: it spent 169 of 321 steps inside 2 cm but never held for more than 4 consecutive steps.

**Timing correction before the freeze.** In the first rehearsal, SAC's first trial included MATLAB start-up cost (11.5 ms per decision, about 2 ms afterwards). `evaluate.m` now runs one unrecorded tuning route per controller first. The repeat gave identical results in all 30 trials apart from timing. The table uses the repeat (`output/tuning-20261227-163319-198`).

**Freeze.** Both policies, the IK controller and the shared source are hashed in `output/freeze.json`. Seed 301 has not been generated. It waits for Abdullah's release.

## Final test, seed 301, released by Abdullah on 27 December 2026

Run once with the frozen controllers: 30 routes, 90 trials, folder `output/final-20261227-184837-446`. All trials are kept. Holds, limits and route pairing were rechecked from the traces. Mean and SD over 30 routes:

| Metric | SAC | TD3 | IK |
|---|---:|---:|---:|
| Success (95% Wilson interval) | 30/30 (88.6-100%) | 29/30 (83.3-99.4%) | 30/30 (88.6-100%) |
| Joint-limit or collision endings | 0 | 0 | 0 |
| Final error (mm) | 5.5 (2.4) | 12.2 (3.1) | 2.1 (1.7) |
| Mean active-target error (mm) | 40.0 (5.5) | 38.3 (7.2) | 34.4 (5.6) |
| Squared action change (rad²) | 0.0023 (0.0002) | 0.0240 (0.0309) | 0.0038 (0.0002) |
| Simulated time (s) | 4.98 (0.49) | 7.64 (3.58) | 4.31 (0.38) |
| Decision time (ms) | 1.89 (0.14) | 1.52 (0.18) | 1.79 (0.27) |

Success does not separate the controllers (McNemar p = 1 for every pair). The paired differences in final error, smoothness and simulated time do. One training seed per agent, so this compares these two trained agents, not SAC and TD3 in general. Seed 301 is now used and must not guide any further tuning.

A short read-only Git listing may have overlapped the start of the final test. It cannot change any trial, and the decision times agree with the rehearsal, so the timing is kept as recorded.
