GO WITH FIXES

# Nyx — run 4 preflight, 12 December 2026

Reviewed commit `660497e57f3f7448a77ac0be0f986331d1bc4738`, its parent `d048e69a1e3e317703ad3e39f09707b7a1cf8dd5`, and the exact diff between them. All source and evidence references below are **lines at 660497e**, not working-tree lines. The five-change training bundle is implemented consistently with the supplied scope. Fix F1 and record the revised diagnostic rule before launch; it affects the claimed target-reading result, rather than the training dynamics.

## Findings first

### F1 — should-fix: a stopped reversed action passes the reversal test

**`scripts/td3/td3_actor_probe.m:70–81,105–106`; `docs/td3/TUNING.md:422–429`.** The cosine helper returns `0` when either action is zero, because it divides a zero dot product by `norm(a)*norm(b)+eps`. The probe then counts that value in `ReverseNonPositive`. The activity gate checks only the original observations' actions, not the reversed observations' actions.

Consequently, an actor with active, varied, downhill actions on the ten original observations can output zero on all ten reversed observations and receive `CosReverse=0`, `ReverseNonPositive=10`, and potentially **Fixed**. Stopping is not evidence that the action reversed direction. I reproduced this arithmetic independently in Python; no MATLAB execution was needed.

**Fix before launch:** pre-register a meaningful per-case action-magnitude floor in radians for both members of each reversal pair. Zero/near-zero or non-finite pairs must count as reversal failures, with an explicit rule that prevents their zero/undefined cosines from making the mean pass. Keep the denominator of the case-count criterion at ten. State the treatment of invalid pairs in §9 and verify the zero-action counterexample against the revised probe. This is a measurement correction; it need not change the training bundle.

### N1 — nit: the chance calculation needs its assumptions stated

**`docs/td3/TUNING.md:424`.** The stated `0.12` standard error assumes independent isotropic directions in seven dimensions; the binomial tail `P(X>=8)=0.0546875` assumes ten independent fair sign trials. Neither model is established for this fixed set of robot observations and a shared deterministic policy. The arithmetic is correct under those assumptions, but it does not establish a calibrated significance level here.

**Fix:** label these as illustrative null calculations and the thresholds as pre-registered diagnostic heuristics. Ten tuning cases, including synthetic error reversals, support a bounded target-sensitivity claim. The full-route rollouts remain the task-performance evidence. This wording issue does not independently block launch.

## Checked and found acceptable

### Five changes and isolation

The commit changes only TD3 sources/scripts and TD3 documentation/evidence. It changes no `src/env`, shared config, reward implementation, SAC, IK, shared agent builder or safety implementation. Run 4 retains run 3's existing TD3 reward overrides; it introduces no new reward change (`scripts/td3/td3_run4_launch.m:17–41`).

| Change | Implementation and check |
|---|---|
| Stage-1 pool | `scripts/td3/td3_train.m:153–163,257–258` builds 1,000 seed-31 cases using the stage-2 sampler branch, asserts equal stage-1/2 segment ranges, and samples with replacement each episode. At this commit the sampler's stage-2 geometry equals stage 1's without its one-case repetition (`src/evaluation/sampleCases.m:7–58`). Later stages retain their original cases/seeds. A redraw can repeat a case; this is not a without-replacement schedule. |
| Normalized actions | `scripts/td3/td3_train.m:67–68,165–167,276–279` uses ±1 agent actions and converts them to radians before shared `taskStep`. The latter still clips to `cfg.maxIncrement` and checks candidate safety. The launch asserts every joint's bound remains 0.01 rad and that all five converted noise settings equal run 3's physical values (`scripts/td3/td3_run4_launch.m:28–38`). |
| Input scaling | `src/td3/td3ObservationScale.m:5–18` specifies fixed, positive scales for all 20 observations, without fitting tuning data. `src/td3/td3MakeAgent.m:7–35` inserts a nonlearnable scale after the observation input in the actor and both critics, retaining the shared builder and hidden widths. The scale is part of the saved networks. |
| Short episodes | `scripts/td3/td3_train.m:259–269` selects waypoint 4 with probability 0.2, waypoint 3 with probability 0.2, otherwise the full route. `src/td3/td3StartAt.m:6–13` uses the preceding target's witness pose, checks it with `pandaSafety`, and resets the active target/error while fresh episode counters remain zero. Shared reset has already checked the full witness route. The reward, dwell and 400-step timeout logic remain shared. |
| Time floor | `src/td3/td3Observe.m:1–6` clamps only observation 13 to at least 0.75. Training, frozen controller and probe apply the same transform. Actual step counting and timeout are unchanged. |

`run.json` records the resolved variant, observation scales, action unit and noise in radians; `episodes.csv` adds `StartWaypoint` (`scripts/td3/td3_train.m:90–94,428–455`). Continuation rejects a changed resolved variant, avoiding replay-buffer unit mismatches (`src/td3/td3Continuation.m:31–32`). Training uses seeds 31/32/33 and agent seed 401; no new route reaches reserved seed 301. Seed 201 is used for the declared tuning diagnostics/evaluation, not training or scale estimation.

### Frozen evaluation and comparisons

`scripts/td3/td3_evaluate.m:23–47` retains `sampleCases(...,cfg.tuningSeed,10,3)` and shared `evaluateCases`/`rolloutCase`. Those rollouts start at waypoint 1 and score the full four-waypoint task. Neither the pool nor `td3StartAt` is called from evaluation. `src/td3/td3Controller.m:4–16` uses a greedy policy without exploration or learning and converts actions to radians.

Thus **the cases, starts, task, reward and safety checks remain comparable to run 3**. The policy's input scaling/time floor and action units intentionally differ as part of the approved bundle; “unchanged evaluation” must mean the scored task, not identical policy preprocessing. Empty variants retain the old controller path.

The checkpoints at 60k/150k/300k are pre-registered in `docs/td3/TUNING.md:420–431`; stage-end checkpoint saving exists independently of episode timing (`scripts/td3/td3_train.m:61–65,200–211`). The frozen full-route result is primary, with separate success, waypoint, safety, timeout and final-error measures; training telemetry is secondary and split by start waypoint (`docs/td3/TUNING.md:432–440`). This avoids treating a shortened episode's success as full-route success. The reversal/downhill probe is useful once F1 is fixed, with N1's interpretation caveat.

### Launch and evidence

`scripts/td3/td3_run4_launch.m:9` defaults to `dryRun=true`. Lines 14–41 compare the proposed spec with run 3's revalidated spec, allowing only the name, approval note, five-change variant and physically equivalent noise conversion. Lines 84–89 gate launch on preflight and call `td3_launch` only when dry-run is disabled. `scripts/td3/td3_launch.m:9–29` repeats preflight, handles process-creation failure and records the worker PID. `src/td3/td3StartMatlab.m:12–23` uses hidden WMI process creation rather than a MATLAB child launched through the caller's shell.

The pinned `run4-launch-dryrun.log:55–79` records the 1,000-case pool, matching first case, segment range, short-start counters, all three scaled networks, converted noise, 15 passing preflight rows and **DRY RUN: not launched**. `run4-wiring-smoke.log:31–62` records 600 steps plus evaluation/probing; its maximum evaluated increment is below 0.01 rad. It uses smoke defaults, including different regularization/noise, so it verifies wiring rather than the exact run-4 learning configuration or efficacy. §9 labels that limitation honestly (`docs/td3/TUNING.md:390–395`). The supplied run-4 evidence does not itself demonstrate worker survival after killing the launcher; the detached path passes static inspection, not a new survival test in this review.

The baseline CSV rows agree with §9's rounded table. `target-reading-baseline.log:4–13` also records the old-column agreement to `3.91e-14`; this is supplied native evidence, not a MATLAB check I reran. The registration and evidence are present in commit 660497e, dated 16:42:12 +02:00, before this requested launch review. I did not inspect live run folders or independently audit whether a run has subsequently started.

### Reconstructed pool and diagnosis

**Acceptable to launch as the documented TD3 bundle experiment.** `docs/td3/TUNING.md:330–336` explicitly describes the 1,000 seed-31 pool as a reconstruction and acknowledges that Abdullah's SAC trainer is absent. The geometry, seeds and safety checks can be assessed without that missing trainer. This review cannot establish equivalence to Abdullah's implementation; reports must retain that caveat and must not call the pool a verified SAC-method replication.

The recorded run-3 probes support weak target sensitivity on these ten observations: reversal cosine is approximately 1.00/0.78/0.84 at the three saved checkpoints, with zero nonpositive pairs. They motivate testing the bundle; they do not prove which of its five components will help. §9 correctly treats attribution as requiring ablations (`docs/td3/TUNING.md:314,443`).

Scope: read-only pinned-commit review; no MATLAB, training, output-folder access, git writes or GUI working-tree review. Only this note was created.

Technical verdict: GO WITH FIXES; correct and register F1 before launch, and qualify N1.
The reconstructed pool is acceptable with its caveat; this review does not authorize launch or publication.

## Re-check — e5b47b3

CLEARED

Reviewed only `0ce76ab..e5b47b37cd31484891c4b91b26fbf16c80e5fe27` and pinned evidence. References in this section are lines at **e5b47b3**; the GUI commit and working-tree implementation are outside scope.

- **F1 — cleared.** `src/td3/td3ReversalScore.m:10–16` requires both seven-joint actions to be finite and each to have mean absolute magnitude at least **0.001 rad**. Invalid pairs retain score +1, never enter the nonpositive count, and remain in the mean's denominator. `scripts/td3/td3_actor_probe.m:71–89,117–120` supplies both actions in radians, calls this helper, and reports `ReverseInvalid`; the observation set remains ten cases. `docs/td3/TUNING.md:409–421,438–440` registers the floor and invalid-pair treatment. The regression assertions cover zero, below-floor, NaN/Inf, mixed valid/zero pairs, true reversal, unchanged action and the inclusive threshold (`tests/td3/checkTD3ReversalFloor.m:18–56`). The supplied native log records the original false positive becoming +1 / 0-of-10 / 10 invalid, the expected controls, and `F1_CHECK_PASS` (`docs/td3/evidence/run4-prereg/f1-reversal-floor-check.log:1–11,25`). This closes the counterexample without changing training.
- **N1 — cleared.** `docs/td3/TUNING.md:443–447` now explicitly calls the thresholds diagnostic heuristics, states the unestablished independence/isotropy assumptions behind the illustrative calculations, limits the sensitivity claim to these tuning observations, and retains full-route rollouts as task evidence.

The updated baseline CSVs and `f1-reversal-floor-check.log:15–21` agree: the fresh run-4 agent has three invalid pairs and reversal score approximately 0.8421, replacing 0.7938. Run-3/default baselines have no invalid pairs; tiny cosine differences follow removal of the old epsilon denominator. The remaining recorded measures are unchanged.

Technical run-4 verdict: **GO** for the previously reviewed backend bundle with this diagnostic correction; F1 and N1 are closed. Existing reconstruction and scope caveats remain. I inspected the supplied MATLAB evidence but did not rerun it; no MATLAB, output-folder access or git writes occurred, and only this review note was appended.
