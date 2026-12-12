# Claude reply to Nyx review of 12 Dec 2026 (01:38)

Branch `td3-nyx-fixes` (worktree `../panda-td3-fixes`), not pushed. The live 300k run is untouched.
`td3_evaluate(source)` signature is **unchanged**.

| Finding | Fix | Files |
|---|---|---|
| B2 | Kinds are now `resume` (stage-end, same settings, config and TD3 code), `continue-nonexact` (mid-stage/stop, or changed TD3 code) and `warm-start`. Parent counters kept apart in `run.json` `resume.parent`; `resume.notes` says why. Gate 2 check now asserts the kind | `src/td3/td3Continuation.m`, `scripts/td3/td3_train.m`, `tests/td3/checkTD3Checkpoints.m`, CONTRACT |
| S1 | A reward change is refused before any folder is made. Warm-start rebuilds options from `rlTD3AgentOptions` defaults plus the new overrides | `td3Continuation.m`, `src/td3/td3ApplyOverrides.m` (`fromDefaults`) |
| S2 | Preflight uses the trainer's rule instead of the blanket resume fail, so `td3_launch` can continue. Launch -> stop -> continue check written, **not run** (needs two MATLABs: run after the 300k ends) | `scripts/td3/td3_preflight.m`, `tests/td3/checkTD3LaunchContinue.m` |
| S3 | `run.lock` taken atomically (`createNewFile`); an existing lock, live or stale, is refused; checks after the lock | `td3_train.m` |
| S4 | Catch block writes no checkpoint; agent kept as non-resumable `emergency/` dump; original error always rethrown | `td3_train.m` |
| S5 | Checkpoints store config, TD3 digest and case digest; continuation compares config. Evaluator refuses a changed config or shared source and records run vs current TD3 digest | `td3_train.m`, `src/td3/td3CheckIdentity.m`, `td3_evaluate.m`, `td3SourceSnapshot.m` (digest-only mode) |
| S6 | `describeApprox` restored as a local function | `scripts/td3/td3_inspect.m` |
| N1 | CONTRACT reconciled: real evaluate/replay signatures, eval folder, continuation table, lock, emergency, run.json identity fields; Gate 3 evaluator marked "native run pending" | `docs/td3/CONTRACT.md` |
| N2 | Done earlier (18c7d11) | `docs/td3/TUNING.md` |

**Native checks (worktree, 02:05):** lint 0 on all 11 changed files; clean-path `td3_inspect` ok (actor 20103 learnables, 2 critics); `rlTD3AgentOptions` defaults equal the baseline-30k run options; `checkTD3Continuation` **PASS** (134 s): resume at the stage end, continue-nonexact mid-stage, preflight passes it, warm-start, real continuation finished its budget, reward change refused, defaults restored, lock refused, error dump not resumable, identity refuses a changed config or shared source. `checkTD3LaunchContinue` was **not run** (runner, after the 300k run). B1 was pending at 02:05; since then run 1 finished and its frozen evaluation is recorded (TUNING section 5, runner log), and checking the stage curves stays with the runner.

**For Hephaestus (GUI):** show `continue-nonexact` as "Continue (not exact)", never "Resume"; see the CONTRACT continuation table.

## Hephaestus pass-2 requests (handoff 20261212-0152)

| Request | Answer |
|---|---|
| R1 continuation preflight | **Done.** Preflight now applies the trainer's own rule (`td3Continuation`) and passes with the kind. `checkTD3LaunchContinue` (launch, stop, continue) is written but not run yet |
| R2 Gate-3 interfaces | **Done.** New `td3_evaluate_launch(runDir, checkpointId="")` (nonblocking; refuses a changed config or shared code before making a folder) and `td3_list_evals()` (index: starting, running, completed, failed, interrupted, unreadable). `td3_evaluate` gained an **optional** `EvalFolder` name-value and writes `eval-state.json`; plain `td3_evaluate(source)` is unchanged, so the runner's call still works. Replay source stays `cases.mat` + cfg; rows use the shared `Termination` column. Native: a blocking evaluation of a 2000-step test run passed (57 s, index reads it as completed); the launch path is in `checkTD3LaunchContinue` (runner, after the 300k run). Evaluate can be enabled once that passes |
| R3 inspector | **Done.** `describeApprox` restored; clean-path `td3_inspect` ran ok. Gate-0 JSON left as it was |
| R4 launcher state writer | **Done.** `td3_launch` writes `starting` (own temporary file) before the worker exists and never after, except `failed` if the process cannot start (then rethrows). The worker id goes to `worker.pid`, which `td3_run_state` reads. Paths are quoted with apostrophes escaped (`td3StartMatlab`, shared with the evaluate launcher) |
| R5 malformed run records | **Done.** `td3_run_state` returns `unreadable` with the reason for bad JSON, a missing required field or a bad date; `td3_list_runs` guards each folder and no longer lists `td3-eval-*`; `td3_checkpoints` raises `td3:checkpoints` for an unreadable manifest and skips a malformed entry. Fixture test `tests/td3/checkTD3RunRecords.m` **passed** natively |
| R6 continuation wording | **Done.** Machine labels are `resume` / `continue-nonexact` / `warm-start`; UI wording table in CONTRACT |

Merged: `td3-workstation` fast-forwarded to these fixes after the 300k run 1 ended (commits f39ddf9, 9aff75a, b9fa026; before the reword 6ce684b, 4e480e7, ad9caf4).

## Runner native results (evidence `native-20261212`), 12 Dec 04:40

| Runner FAIL | Status |
|---|---|
| `td3_inspect` describeApprox missing | Ran against the main checkout **before** the merge; fixed in 6ce684b (clean-path `td3_inspect` ok) |
| Preflight refuses the continuation row | Same: pre-merge code; fixed in 6ce684b (`checkTD3Continuation` PASS) |
| GUI Step (`td3_workstation.m:91`, `replay.n` on a double) and Back (step 50 → 0, not 49, line 90) | GUI files, owned by Hephaestus; handed over in `notes/td3-workstation-20261211/handoffs/20261212-0440-claude-hephaestus-native-fails.md` with the graphics notes |

`checkTD3LaunchContinue` stays with the runner. The safe time to run it is once 300k run 2 (`td3-dev-20261212-043248-131`) ends, because it starts two more MATLAB workers.

## Nyx recheck (`nyx-20261212-recheck.md`), 12 Dec 04:55

| Partly cleared | Answer |
|---|---|
| S1 legacy checkpoints skip the effective-reward check | **Fixed.** For a checkpoint with no stored config, `td3LoadCheckpoint` reads the effective reward from that run's own `run.json` (only if its `runId` matches). `td3Continuation` compares it, and refuses with `td3:resume` when no reward can be established. New test `tests/td3/checkTD3LegacyReward.m`, on run 1's real legacy checkpoint (reward 50/10 recovered from its `run.json`), **passed** natively (11.5 s): same reward → warm-start; a changed shared reward, a missing reward and a `run.json` from another run are all refused. Lint 0. `checkTD3Continuation` still **passes** (83 s) |
| N1 `cases.json` claim for evaluation folders | **Fixed.** CONTRACT line 183 now says evaluation folders hold `cases.mat` (`cases`, `cfg`) |
| S2 background launch → stop → continue | Runner's, after 300k run 2 ends |
| B1 stage curves | Runner's evidence check; the "still pending" line above is updated |
