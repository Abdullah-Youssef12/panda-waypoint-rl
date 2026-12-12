KEEP RUNNING

# Nyx — run 5 post-launch review, 12 December 2026

Reviewed pinned commit `1cc2698a28f0a6cc67faecde1aacd7dbda36a618` and exactly `360452d..1cc2698`. All file:line references below refer to **1cc2698**. No code defect in this delta warrants stopping the reported live run. The barrier is a reasonable bounded experiment, not evidence yet that the failure mode is fixed.

## Findings first

**Should-fix for analysis, not a reason to stop — headerless penalty log.** `scripts/td3/td3_train.m:333–334,506–510` appends three numeric fields to `barrier.csv` without initializing a header or declaring its schema in §10. Its columns are **Episode, GlobalStep, Barrier**, where Barrier is the undiscounted sum of per-step penalties for that episode. Analysis must explicitly read it as headerless, assign these names and join by Episode/GlobalStep, rather than assume a conventional named table. For completed episodes, agent-training return is `episodes.Return - Barrier`. Preserve the live file; document the schema and use the appropriate reader. Add a header for future runs with matching reader handling.

**Nit — the 60k interpretation needs safeguards.** `docs/td3/TUNING.md:478` registers fewer than 50% joint-limit endings in the last 20 episodes and mean waypoints above 0.35. Keep that rule fixed, but report the sample/window, `StartWaypoint` mix, collisions and timeouts alongside it. Replacing joint-limit endings with self-collisions, timeouts or less waypoint progress is not a demonstrated fix. Reward shaping can also encourage premature termination rather than prolonged residence in the costly region. This is a monitoring caveat, not a defect requiring an immediate restart.

## Requested checks

**1. Nested-function sharing — passes static review.** `scripts/td3/td3_train.m:83` explicitly initializes `epBarrier`, `envReward` and `barrier` in the parent workspace before creating the environment callbacks. `reset` clears the episode accumulator (`:259,273`), each counted step adds its penalty (`:296–299`), and `finishEpisode` logs it before the next reset (`:313–334`). The repeated zero assignment in reset is harmless. The step output `reward` remains local to that callback and is returned after subtraction; `envReward` preserves the original value. This follows the documented [MATLAB parent/nested workspace sharing rules](https://www.mathworks.com/help/matlab/matlab_prog/nested-functions.html). I found no new conflicting declaration or lifetime problem.

**2. Reward accounting — passes, with the log-schema issue above.** The callback first calls shared `taskStep` in radians, then verifies the eight shared reward components against its returned reward (`scripts/td3/td3_train.m:278–295`). It saves that reward as `envReward`, computes the penalty from the accepted `state.q`, and returns `reward - barrier` to the agent (`:296–299`). That is the reward output consumed by the [function environment during training](https://www.mathworks.com/help/reinforcement-learning/ref/rl.env.rlfunctionenv.html).

Trace column `Reward` stores `envReward` (`:308–311`); episode Return and reward-component sums come from those trace rows (`:327–332`). Recent-return telemetry and stage-return plots therefore remain environment-return measures, not the shaped training return. Learning losses and TD targets legitimately reflect the shaped reward. The penalty is recorded separately per completed/truncated episode. An interrupted incomplete episode has no completed penalty row; a crash between the two appends can leave an unmatched row, so readers must join by identifiers rather than row position.

The environment-validation call returns before counters/penalties are applied (`:280–282`); actual counted training steps apply the barrier. This avoids accumulating validation penalties in an episode. On an unsafe attempted move, shared `taskStep` retains the old accepted pose, so the extra penalty uses that pose, not an unsafe candidate (`src/env/taskStep.m:27–36`). The original failure penalty remains intact.

**3. Isolation and safety — passes for this delta.** Only six TD3 script/source/documentation/evidence files change. No shared environment, config, reward weights, SAC, IK or safety code changes. The launcher copies run 4's overrides and reward overrides and asserts equality outside the new barrier/name/note (`scripts/td3/td3_run5_launch.m:12–27`). It requires a fresh run and keeps training/agent seeds separate from 201/301.

`src/td3/td3Variant.m:20,28,37–38` defaults the barrier off and validates finite nonnegative parameters, requiring a positive margin at most 0.5 rad when enabled. The new value is recorded through the existing spec/resolved-variant manifest (`scripts/td3/td3_train.m:436–455`). Changed variants cannot reuse an old replay buffer through continuation (`src/td3/td3Continuation.m:30–35`).

Shared `taskStep` still clips every requested increment to ±0.01 rad and checks `pandaSafety` before accepting movement (`src/env/taskStep.m:6–10,27–36`; `config/projectConfig.m:12`). The barrier neither clips joints nor bypasses joint-limit/self-collision termination. It **does change TD3's training reward**, as declared, although the shared reward implementation and weights remain unchanged.

Evaluation still uses the frozen greedy controller and shared full-route scorer, with no barrier subtraction (`scripts/td3/td3_evaluate.m:25–47`; `src/td3/td3Controller.m:8–16`; `src/evaluation/rolloutCase.m:5–15`). Consequently its Return measures the same task reward as run 4, not run 5's shaped training objective.

**4. Scale — sensible to try, large enough to matter.** `src/td3/td3LimitBarrier.m:6–10` implements the stated quadratic cost, summed over joints, using distance to the nearer stop. It is zero at and beyond the 0.3 rad margin, continuous with zero slope at that margin, and bounded by 0.5 per joint per step. The seven-joint bound is 3.5 per step. The parameters are a strength and angular margin, not two reward weights.

The following are arithmetic checks of the implemented formula, independently calculated in Python; they are not measured learning results:

| One joint's distance from its nearer stop | Penalty/step | Progress reward equivalent at 50/m | Cost over 10 dwell steps |
|---|---:|---:|---:|
| 0.30 rad | 0 | 0 mm | 0 |
| 0.20 rad | 0.0556 | 1.11 mm | 0.556 |
| 0.15 rad | 0.125 | 2.50 mm | 1.25 |
| 0.10 rad | 0.2222 | 4.44 mm | 2.22 |
| At the stop | 0.5 | 10.0 mm | 5.0 |

A 30-step inward traverse at 0.01 rad/step, sampling distances 0.29 through 0 rad, costs approximately **5.253 per joint**, before the unchanged failure penalty of 12 if a subsequent move violates the limit. One joint's maximum 10-step dwell penalty is 5, below waypoint reward 10; multiple joints add. Prolonged residence can dominate: 24 steps at one stop cost 12 undiscounted. These comparisons explain both the useful dense warning and the possibility of avoidance/stalling/early termination. The penalty is not guaranteed to preserve the original optimal policy, and “larger is better” does not follow.

**5. Evidence and decision.** The pinned dry-run log records zero barrier on all 1,000 stage-1 initial poses and the tested short-episode witness starts, all 15 passing preflight checks, a fresh spec and no dry-run launch (`docs/td3/evidence/run5-dryrun.log:1–23`). The launcher also asserts off/stop/half-margin values (`scripts/td3/td3_run5_launch.m:31–38`). These checks support the scale and wiring but do not execute the new training callback or prove improvement. Zero cost on starts also does not prove every intermediate/final target pose is outside the barrier.

Continue to the registered 60k diagnostic, keeping the barrier fixed for this trial. Report raw task return and the reconstructed shaped return separately, and assess waypoint/safety outcomes rather than raw return alone. No immediate stop is justified by the pinned code or the supplied evidence. The supplied run-4 failure account is motivation; I did not independently recount its live output.

Scope: no MATLAB execution, git writes, working-tree implementation review or live output-folder access. This is a source/evidence verdict for the pinned implementation, not verification of the running worker's loaded source or current health. Only this review note was created; no process was controlled.
