# SAC handoff for Ahmed
Franka Panda sequential waypoint reaching | Abdullah Youssef | 13 December 2026

The frozen SAC controller completed 200/200 initial and 1,000/1,000 extended independent validation routes. The extended study verified all 4,000 ordered holds with zero safety violations. The team still needs to compare SAC, TD3 and IK on the same 30 unseen routes. Keep evaluation seed 301 sealed until all three controllers are frozen.

## What the scores mean
| Run | Full routes | What this measured |
|---|---|---|
| Original online training | 3/120 | Exploratory actions while the weights changed. Some routes repeated. |
| Approach 3 on seen routes | 45/56 | Original weights with real time and 1.60x offsets. |
| Approach 4 online | 6/6 | Six finished episodes during fine-tuning. A seventh stopped mid-route at the step cap. |
| Approach 4 on seen routes | 56/56 | Frozen controller, one attempt per distinct historical full training route. |
| Development | 12/12 | Repeated checks used to select the checkpoint. |
| Fresh validation | 200/200 | Four new seeds, 50 routes each, after selection. |
| Extended validation | 1,000/1,000 | Twenty fresh seeds, all 4,000 holds completed. |
| Official comparison | Pending | 30 identical unseen routes for SAC, TD3 and IK. |

The same frozen controller scored 56/56 on seen routes, 200/200 on the first holdout, and 1,000/1,000 on the extended holdout. The observed gap is zero percentage points. The extended 95% Wilson interval is 99.617% to 100%. The result applies to this simulator and sampler. It does not establish that SAC will succeed on every route or outperform TD3.

## What the TD3 owner needs first
1. Align the tracked hand point, observation scaling, action units and reward before training. Page 2 gives the exact quantities.
2. Agree on the curriculum, training budget and seeds. Page 3 separates the experiments from the selected controller's training history.
3. Use the checks on page 4 before a long run. Page 5 gives the comparison protocol and the evidence to return. Pages 7 onward cover the experiment history, extended results and runnable bundle.

> The SAC changes are local and uncommitted. The shared repository may differ. Request the local files listed on page 5 before assuming the two environments match.

---

# The shared environment contract
A route starts at a safe seven-joint pose and contains four sampled XYZ targets in the robot base frame. Visit them in order without obstacles or reordering. Only the learned policy proposes joint motion. Use FK and safety checks for simulation. Keep IK, scripted motion and witness trajectories out of learning and replay.

## What the policy sees at every step
| MATLAB rows | Raw observation | Transform before the network |
|---|---|---|
| 1-7 | Current arm angles, radians | Keep all seven. The same hand position can come from different joint configurations. |
| 8-10 | Active target minus TCP position, metres | Multiply only this XYZ vector by 1.60. Keep physical distances unchanged. |
| 11 | Active waypoint, 1 through 4 | Preserve the target index. |
| 12 | Consecutive hold intervals / 10 | Preserve the fraction so the agent knows how much holding remains. |
| 13 | (400 − elapsed steps) / 400 | Preserve actual time. Never clamp or replace it with a constant. |
| 14-20 | Previous applied increments, radians | Use the motion actually applied after clipping. Reset to zero. |

Use timeAwareV1(raw,1.6) once. The network then standardizes its inputs using the fixed center and scale on page 4. This is one 20-value observation. The earlier 12-value description predates the implemented controller.

## From action to the next waypoint
1. Track panda_hand_tcp, 0.1034 m along the local Z axis from panda_hand. Keep both finger positions at 0.04 m. Reset the index to 1, elapsed steps and hold count to zero.
2. Output seven normalized increments in [−1, 1]. Multiply once by 0.01 rad per joint. Check candidate joint limits and self-collision before applying the move. Reject an unsafe pose, apply zero motion and terminate with reward −12.
3. Compute FK at the accepted pose. A hold interval counts only when both ends of the 0.05 s step are within 0.02 m. First arrival alone earns no interval. Leaving resets dwell.
4. Ten consecutive intervals earn one hold. Advance after targets 1-3 without resetting time. Completing target 4 ends the episode successfully. Success takes priority at step 400.

> The local deadline is 400 steps, or 20 simulated seconds. Confirm the horizon, workspace, action bounds, collision settings and network sizes against the official starter configuration before assessment.

---

# Reward and training history
Both agents need the same physical reward. Compute distances in metres against the waypoint active before the move, including the step that advances the index. Using the new target for the second distance would penalize completion.

## Full-task reward for a safe step
| Component | Contribution | Interpretation |
|---|---|---|
| Progress | 20 × (distance before − distance after) | Moving 1 cm closer earns +0.20 before other terms. |
| Dwell | +0.05 per valid interval | A broken hold resets the count. |
| Completion | +4 per waypoint, +8 extra on the fourth | The final hold earns both bonuses. |
| Smoothness | −0.01 × sum((delta − previous delta)²) | Use all seven applied increments in radians. |
| Time | −0.01 per step, −4 on timeout | Unsafe actions receive only −12. |

## Curriculum used by the selected SAC branch
| Stage | Reset distribution and horizon | Training / development seeds | Progress weight |
|---|---|---|---|
| One target | New safe starts, 2.2-3.2 cm targets, 150 steps. Gate used 2.4-5.2 cm. | 31 / 10031 | 60 |
| Two targets | Ordered legs of 3.2-7.5 cm, 275 steps. | 32 / 10032 | 20 |
| Four targets | Ordered legs of 6-16.5 cm, 400 steps. | 33 / 10033 | 20 |

The one-target screen crossed progress weights 20 and 60 with uniform replay, uniform replay with hindsight, and prioritized replay with hindsight. Candidate 4 used uniform replay with hindsight and weight 60. Hindsight relabeled the agent's own experience. Replay was cleared at stage changes. No near-target bonus was added to the final reward.

The selected branch recorded 30,000 one-target steps, 10,000 two-target steps, 48,978 full-route steps and 1,022 fourth-target-only steps before the last 1,500-step continuation. The fourth-target practice used training starts only. All scored routes began at waypoint 1.

> Do not turn these branch counts into a TD3 budget. The wider SAC search included abandoned runs and competing candidates. Agree on how both methods will be charged before claiming a matched comparison.

---

# What changed and how to transfer it
Early SAC policies produced nearly identical commands for different targets. Later policies often stalled near waypoint 4. Fixed-pose probes showed that changing only the remaining time could reverse progress. The final controller keeps the true clock and gives relative position a stronger signal.

| Version | Development result | What changed |
|---|---|---|
| 1. Original | 1/12 | Trained and evaluated at gain 1.00 with actual time. |
| 2. Archived | 12/12 | Gain 1.40 and constant time. Excluded from the time-aware comparison. Its older 200/200 used different seeds. |
| 3. Time-aware | 10/12 | Original weights, actual time, gain 1.60 only at inference. |
| 4. Selected | 12/12 | Migrated replay and fine-tuned at gain 1.60. The same transform is used for evaluation. |

## TD3 implementation checklist
1. Check makeTD3.m. The inspected local factory sets the hidden width and keeps replay. It does not by itself reproduce SAC's scaling. The SAC actor and twin critics use two 128-unit hidden layers and Leaky ReLU with slope 0.01. Match the approved architecture and document differences.
2. Reuse sacObservationScaling.m for the actor and both critics. Standardize each transformed feature as (value − center) / scale. Joint centers are limit midpoints with half-range scales. XYZ uses zero center and sqrt(0.02 × workspace span) per axis. Index uses 2.5 and 1.5. Dwell and time each use 0.5 and 0.5. Previous motion uses zero and 0.01.
3. Use the same transform on reset, current and next observations and frozen inference. If replay already stores transformed data, never transform it again. Verify a physical +1 cm X offset becomes +0.016 m before normalization while reward still sees +0.010 m.
4. TD3 uses a deterministic actor, twin critics, delayed policy updates and target-policy smoothing. Add exploration noise during collection and disable it for evaluation. Log the exploration and target noise separately. SAC's entropy weight of 0.04 has no TD3 equivalent.
5. Test zero action, clipping, joint-limit and collision rejection, interrupted dwell, ordered holds, timeout and checkpoint reload. A normalized +0.5 should request +0.005 rad. A logging boundary alone must never set the replay terminal flag.

> SAC corrected ten artificial terminal flags in 50,000 transitions. All 1,500 new transitions reproduced exactly offline. Preserve true failures, successes and the configured task timeout.

---

# Freeze and compare the controllers
The last SAC run used reset seed 41033, an 80,000-entry buffer and Adam rates of 0.0001 for the actor and 0.0003 for both critics. Earlier weights were trained at gain 1.00. Development improved from 9/12 at 500 steps to 12/12 at 1,000 and 1,500. Training stopped at the second perfect check. Mean final error broke the tie, falling from 1.298 to 1.007 cm.

## Reference metrics for the frozen SAC controller
| Metric | Seen routes | Independent validation |
|---|---|---|
| Complete routes and ordered holds | 56/56 and 224/224 | 200/200 and 800/800 |
| Collisions / joint violations / timeouts | 0 / 0 / 0 | 0 / 0 / 0 |
| Mean final error / simulated duration | 0.969 cm / 7.13 s | 0.965 cm / 7.14 s |
| Mean computer time per route | 1.38 s | 1.62 s |
| Mean route sum of squared changes | 0.000669 rad² | 0.000654 rad² |

Each validation seed (42033, 43033, 44033, 45033) produced 50/50. The routes were checked against 642 distinct historical routes. Wall time depends on worker load. Compare smoothness on shared successes as well as all trials, with zero initial motion.

## Decisions before the official run
1. Confirm the starter configuration and common budget. The brief gives 300,000 steps per run provisionally. SAC tracked 290,500 confirmed across experiments plus 5,000 reserved, leaving 4,500 locally. This accounting alone cannot establish equal training. Agree on reward stages, starts, seed schedule, search costs and stopping rules. Local agent seed is 401.
2. Verify Progress 3 separately. The selected SAC checkpoint still needs documented results on the required ten tuning cases under the agreed protocol (local seed 201). The course tuning set is a separate deliverable from the two independent holdouts.
3. Freeze SAC, TD3 and adapted IK before generating the same 30 unseen cases once. Use the shared step function, include every failure and return the TD3 checkpoint, callable loader, settings, seeds, actual step counts, learning curves and per-route traces.

## Files to exchange from the local SAC review checkout
- Shared setup: projectConfig.m, pandaModel.m, taskReset.m, taskStep.m, taskObservation.m, sampleCases.m, makeWaypointEnv.m and rolloutCase.m.
- Scaling and evaluation: approach3/timeAwareV1.m, src/agents/sacObservationScaling.m and approach4/loadFrozen4.m. Use the loader with raw observations.
- Evidence in output/approach4-v1/: step1500.mat, scores.csv, metrics.csv, all-episodes.csv, checks.csv and curves.png. Keep the official assessment sealed.

---

# MATLAB integration reference
Use these values to check the TD3 checkout against the SAC review copy. The configuration is marked provisional. Keep a copy of any agreed changes alongside both agents' run records.

## Changes relative to the original environment
| Component | Local SAC review behaviour |
|---|---|
| makeWaypointEnv | Accepts a custom step function, action bounds and reset function. The default interface uses physical radians. The normalized interface needs explicit conversion. |
| taskReset and taskStep | Reset validates the configured number of targets and route duration. Success uses the last supplied target instead of a hard-coded index 4. The full-task reward is unchanged. |
| sampleCases | Supports shorter curricula, prescribed first directions and first-leg ranges. The final task still requires four ordered targets. |
| Observation and replay | Raw taskObservation keeps physical units. Apply the gain in the learning and inference wrappers. Network normalization happens separately inside the actor and critics. |

## Local sampling and safety settings
- Workspace minimum [0.30, -0.30, 0.15] m and maximum [0.65, 0.30, 0.60] m. The start center in radians is [0, -0.785, 0, -2.356, 0, 1.571, 0.785].
- Start perturbation bounds are ±[0.12, 0.10, 0.10, 0.12, 0.10, 0.10, 0.10] rad. Reuse the sampler for route generation. Matching a seed alone does not guarantee identical routes if sampling arguments differ.
- The Panda model supplies the seven joint limits. Keep the same self-collision exclusions for parent-child pairs and the fixed panda_link7/panda_hand mesh overlap. Record each rejected pose by reason.

## Before spending TD3 training steps
1. On a shared development case, compare raw observations and scaled inputs from both wrappers. At elapsed step 100 the time fraction must be 0.75 before internal normalization.
2. Feed both environment wrappers the same test increments outside learning. Compare applied increments, TCP location, reward, dwell, index and terminal flags step by step. Keep these checks out of replay.
3. Save and reload TD3. With exploration disabled, reproduce the same commands and outcomes. Record the route IDs, starting joints and targets alongside the seed.

> For a matched study, document any different input gain schedule. SAC inherited weights trained at 1.00 before switching to 1.60. Starting TD3 directly at 1.60 matches the final interface but changes the training history.

---

# How the work progressed
The project began with Panda visualization and forward kinematics at home and at a candidate start. The Progress 1 formulation defined the target offset, active index, hold progress, joints, seven increments and episode logic. SAC and TD3 were selected for continuous control. The final environment expanded the observation to 20 values, including previous increments and time, and tracks a fingertip TCP.

## Troubleshooting and decisions
| Stage | Evidence and response |
|---|---|
| Fixed-route baseline | The 60k attempt missed its gate and scored 0/10 on varied tuning routes. Mean final error was 11.76 cm. Commands changed very little as the goal changed. |
| Corrective retries | A 40k checkpoint completed two fixed-route holds yet still scored 0/10 on varied cases at 20.09 cm mean final error. That drove the move to varied starts and nearby resampled targets. |
| Agent and environment diagnosis | Checked observation ordering, goal and dwell changes, scaling, reload, deterministic commands, applied motion and critic behavior. Added separate tolerance-entry and uninterrupted-hold metrics. Leaky ReLU, normalization and fixed entropy were investigated. Their individual contributions were never isolated by a matched ablation. |
| Hindsight validation | 56 relabeled episodes and 2,962 transitions reproduced through taskStep. Resampled routes and relabeling used genuine SAC commands. IK and scripted trajectories stayed outside learning and replay. |
| Curriculum and transfer | Screened six replay and reward combinations, then promoted the stronger candidates. Candidate 4 used uniform replay with hindsight and progress weight 60 in Stage 1. The four-target campaign missed its gate. |
| Fourth-target practice | Interleaved ordinary resets with safe training-only starts near the fourth target. The selected source checkpoint completed 1/12 using its original inputs. Frozen time-floor experiments improved results while exposing the importance of the clock input. |

## Budget ledger
The project used a provisional 300,000-step local ceiling. Before the six-candidate campaign, 150,000 training steps were confirmed and 5,000 reserved for an interrupted run. The campaign used 130,000 more. Fourth-target focus brought the log to 285,000, and subsequent work brought it to 289,000 before Approach 4. The final continuation used 1,500 steps. The total is 290,500 confirmed, 5,000 reserved and 4,500 available. Counts include separate experiments and abandoned branches.

---

# The two consistency fixes
The original controller's 3/120 exploratory full-route result contains repeated cases and changing weights. Comparing that percentage with the frozen validation result combines changes in policy, exploration and preprocessing. Re-evaluation on 56 unique, previously seen routes isolates the frozen performance on the training side.

## Real-time input and steering
| True-time XYZ gain | Full routes / 12 | Total holds / 48 | Mean final error |
|---|---:|---:|---:|
| 1.00 | 1 | 32 | 6.163 cm |
| 1.20 | 2 | 37 | 5.124 cm |
| 1.30 | 3 | 39 | 4.499 cm |
| 1.40 | 5 | 41 | 3.570 cm |
| 1.50 | 7 | 43 | 2.860 cm |
| 1.60 | 10 | 46 | 2.003 cm |

At eleven sampled baseline failure poses, changing only time from 100% to 5% reversed the sign of one-step progress at gains 1.00 and 1.40. On the two 1.60 failures, the closest distances to waypoint 4 were 2.240 cm and 2.078 cm. Constant-time Approach 2 scored 12/12 and 200/200 on its own holdout. Approach 4 uses the true clock.

## Consistent replay and continuation
- Checked all 50,000 source replay rewards, normalized actions and transition boundaries. Applied the 1.60 transform once to both current and next observations. Corrected ten logged artificial checkpoint cutoffs to nonterminal so targets could bootstrap.
- Preserved the saved actor, twin critics, target critics, entropy state and Adam moments with 89,532 prior updates. Exact restoration of every internal scheduler counter was not independently established.
- Kept the architecture and reward. Used reduced learning rates, actual time and full-route resets. The 1,500-step run logged six successful completed episodes. Episode 7 ended at the training boundary after three holds. Its 208 steps count toward the budget.
- Development moved from 9/12 to 12/12 and 12/12 at 500, 1,000 and 1,500 new steps. The two perfect checks triggered the stopping rule. Mean final error selected the 1,500-step checkpoint.
- Independently reconstructed all 1,500 new transitions with zero observation or reward discrepancy. The exact selected weights, preprocessing and checkpoint hash were fixed before validation.

---

# Extended independent validation
The 1,000-route study used 20 new seeds, 81001 through 81020, with 50 full routes per seed. The original 200-route validation used 42033, 43033, 44033 and 45033. Each experiment used deterministic actions and the unchanged physical environment.

| Metric | Extended result |
|---|---:|
| Full routes and ordered holds | 1,000/1,000 and 4,000/4,000 |
| W1, W2, W3 and W4 completion | 1,000/1,000 each |
| Per-seed completion | 50/50 for every seed |
| 95% Wilson confidence interval | 99.617% to 100% |
| Seen-set minus extended success | 0.00 percentage points |
| Collisions, joint-limit violations, timeouts | 0, 0, 0 |
| Interrupted holds | 0 |
| Simulated completion time, mean / min / max | 7.174 / 4.800 / 10.650 s |
| Computer time, mean / min / max | 1.590 / 1.031 / 6.158 s |
| Final error, mean / min / max | 0.992 / 0.425 / 1.568 cm |
| Mean per-route sum of squared action changes | 0.00064984 rad² |
| Mean absolute increment and peak observed increment | 0.002212 and 0.009644 rad |
| Mean TCP travel | 0.4795 m |

## How the evidence was checked
The route bank was locked before scoring. Each signature combined seven starting angles with twelve ordered XYZ values. Full signatures and target sequences were checked against 842 archived routes and 831 distinct waypoint sequences. No overlaps or replacements occurred.

The independent audit reconstructed 143,474 evaluation transitions, including requested and applied actions, offsets, clock values, reward terms, dwell and terminal flags. Before-and-after fingerprints matched for the actor, critics, target critics and all 51,500 replay entries on each worker. The archived experiment files retained their hashes. The study used zero training steps.

> The observed result passed the agreed threshold of at least 99% full-route success with zero violations. There were no failed routes to diagnose. The selected controller remains Approach 4.

---

# Validation outcomes
![Outcomes](evidence/extended/outcomes.png)

Success intervals by seed use 50 episodes each. The narrower 99.617% to 100% interval uses the full 1,000-route sample. Simulated time counts environment steps. Computer time depends on the machine and four-worker load. Final error is the distance to the last active target at episode termination.

---

# Where the controller was evaluated
![Coverage](evidence/extended/coverage.png)

Targets ranged from X 0.3000 to 0.4496 m, Y -0.2685 to 0.2838 m and Z 0.2796 to 0.5999 m. Starting TCP X ranged from 0.3000 to 0.3518 m. The local workspace extends to X 0.65 m. The sample establishes performance within the current nominal sampler. Farther X, the low Z region, physical hardware and sensor disturbances remain unverified.

The report and subgroup CSV break down success by seed, nominal route-length thirds, transition distances, dominant initial direction and starting region. The sample contained no dominant -X starts. All represented subgroups completed every route.

---

# Run the bundle and prepare the comparison
## Reproduce SAC
1. Unzip the bundle. Open its root folder in MATLAB R2024b Update 5 with Robotics System Toolbox, Reinforcement Learning Toolbox and Deep Learning Toolbox. Run smokeApproach4.
2. The bundle adds the saved policy and exact local runtime files. The smoke test uses the first development route from seed 10033. It checks all four holds and matches all seven requested increments against the saved trace. The bundle loader reads models/sac/step1500.mat directly.
3. When integrating, call the loader with the 20 raw observation values and simulated state. The same evaluator can call TD3 and IK through a controller that returns seven physical increments. Keep any algorithm-specific input adapter around its own controller.

## For the SAC branch
Publish the reviewed MATLAB runtime, portable loader, smoke test, checkpoint and its checksum, and the small evidence tables. Attach larger trace archives as release assets if needed. The work is currently local. Review shared environment changes with the team before merging. A final MAT file on its own lacks the required input wrapper. The older generic evaluate.m dispatcher does not apply the Approach 4 metadata directly.

## For Ahmed and the team
- Align the course-approved world, reward, hold logic, sampler, seed schedule, budget and controller timing before comparing. Use the same route data as well as the same seed. Ensure exploration is disabled at evaluation.
- Keep the training history visible. SAC used a curriculum, candidate screening, replay relabeling in Stage 1, fourth-waypoint-focused practice and a 1.60 input-gain continuation. A TD3 run starting at gain 1.60 shares the final interface and has a different training history. Report differences in tuning and budget.
- Progress 3 asks for ten cases from the tuning seed. The prior tuning numbers belong to earlier controllers. The selected Approach 4 ten-case tuning run is still outstanding.
- Freeze all three controllers before generating official seed 301. Report every one of the same 30 routes, including failures, ordered holds, error, time, motion and safety. Treat the already examined 1,000 routes as development evidence if they guide subsequent model changes.
- Return the TD3 controller loader, frozen checkpoint, settings and seed manifest, actual step counts, per-route traces and plots. The selected SAC controller and local evidence are ready for the team integration review.
