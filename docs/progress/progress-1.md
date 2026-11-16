# Progress 1 — Panda setup and RL formulation

## Member 1 · Robot setup and forward kinematics

Run `show_robot` after `startup`. The robot is loaded with `loadrobot("frankaEmikaPanda")`. The frame used for measurements is `panda_hand`, with positions expressed in the base frame. The two finger joints stay fixed at 0.02 m each during kinematic simulation. The model's home pose is shown for FK. The task starts in the sampled, collision-checked region.

| Configuration | q1 | q2 | q3 | q4 | q5 | q6 | q7 | X | Y | Z |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Home | 0 | 0 | 0 | −1.57080 | 0 | 0 | 0 | 0.35950 | 0.00000 | 0.64350 |
| Example task start | 0.00394 | −0.43587 | −0.09431 | −2.22883 | 0.03706 | 1.76678 | 0.71139 | 0.41784 | −0.03918 | 0.54019 |

Joint angles are in radians and positions are in metres. The source CSV contains unrounded values. The colored arrows show the frame axes (X red, Y green, Z blue).

![Panda home with end-effector frame](evidence/pose-1.png)
![Panda task start with end-effector frame](evidence/pose-2.png)

## Member 2 · RL task

The physical state is seven joint angles. The episode state also carries the four targets, the active target, the elapsed steps, the current hold count, and the previous increment.

| Observation slots | Meaning | Why included |
|---|---|---|
| 1–7 | Arm joint angles (rad) | Identify the current pose and proximity to joint limits. |
| 8–19 | Four XYZ vectors from the tool to the targets (m) | Give the policy the ordered goals and remaining displacements. |
| 20–23 | One-hot active waypoint index | Identify which target controls progress. |
| 24 | Hold count divided by 10 | Tell the policy how much of the current hold remains. |
| 25–31 | Previous clipped joint increments (rad) | Expose the history used by the smoothness penalty. |
| 32 | Remaining fraction of the episode | Tell the policy how much time remains. |

The action is a seven-element vector of joint increments in radians. Clip each increment to the shared per-step limit. Check the resulting candidate pose before applying it. The task uses no obstacle and has no orientation requirement.

Reset samples a valid start and four ordered target positions. Set the active index to one, clear the dwell counter, elapsed steps, and previous increment, then compute the initial observation. Advance the target only after ten consecutive valid steps within 2 cm. Reset the dwell count when the tool leaves tolerance. Completing the fourth hold succeeds. A limit or collision violation fails immediately. Reaching the step horizon with a target outstanding times out.

```mermaid
flowchart TD
    A[Reset to a safe start] --> B[Clip increment and check candidate]
    B -->|Violation| C[Terminate as failure]
    B -->|Valid| D[Update pose and target error]
    D -->|Outside tolerance| E[Clear dwell]
    D -->|Within tolerance| F[Increase dwell]
    F -->|Ten consecutive steps| G[Mark waypoint complete]
    G -->|Fourth waypoint| H[Terminate as success]
    G -->|More waypoints| I[Advance and clear dwell]
    E --> J{At episode limit?}
    F -->|Hold incomplete| J
    I --> J
    J -->|Yes| K[Terminate as timeout]
    J -->|No| B
```

Reward progress using the decrease in distance to the same target across the step so the target switch cannot distort the distance term. Give a small reward for legal in-tolerance steps, a larger reward for completing a hold, and an additional success reward. Penalize squared changes in normalized joint increments to encourage smooth motion. Apply a step cost for efficiency and explicit penalties for constraint failures and timeouts. All development weights are in the common config.

## Member 3 · SAC

SAC is an off-policy actor–critic for continuous actions. A stochastic actor learns a distribution over the seven increments and twin critics estimate action values from replay. Its entropy term promotes exploration of coordinated increments, including near-zero actions during holds. The frozen evaluation uses the greedy deterministic policy from the actor.

## Member 4 · TD3

TD3 is an off-policy method with a deterministic actor over the same seven increments. Its twin critics and smoothed target actions reduce the effect of overly optimistic value estimates, while delaying actor updates gives the critics time to improve. Training noise supplies exploration. The frozen controller uses the deterministic action.

## Member 5 · Sampling and evaluation protocol

Use separate seeds for training, reset validation, the random baseline, tuning, and the final comparison. A case consists of a case ID, a seven-angle start, and a matrix of four ordered XYZ positions. Provisional targets are generated with FK from collision-checked joint-space witnesses. Those witnesses are available to the scripted validation and absent from policy observations. Save per-step errors, dwell, rewards, termination, and increments, then derive per-case results. Reserve all 30 final cases until settings are frozen.

## Work breakdown through Progress 2

| Member | Progress 1 contribution | Progress 2 contribution and handoff |
|---|---|---|
| 1 | Robot diagrams, frame, FK | FK and safety helpers to Members 2 and 5. Own the constraint checks. |
| 2 | RL formulation and state diagram | Environment and two scripted traces. Supply observation and action specs to Members 3–5. |
| 3 | SAC justification and proposed curriculum | SAC factory and shared training runner to Member 4. |
| 4 | TD3 justification and matched-run rules | TD3 factory and training reproducibility cross-check with Member 3. |
| 5 | Sampling and evaluation protocol | Case sampler to Member 2, reset validation, rollout runner, and 30-case random baseline. |

Development values are subject to course confirmation. Reviewers should confirm the supplied project utilities and settings before using this package for assessment.
