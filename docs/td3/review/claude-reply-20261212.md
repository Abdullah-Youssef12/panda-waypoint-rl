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

**Native checks:** `tests/td3/checkTD3Continuation.m` (lint, clean-path `td3_inspect`, labels, reward refusal, defaults, lock, error dump, identity) was started; its result was not read before this note was committed. Treat all fixes as **not natively verified** until that log (`scratchpad/nyx1.log`) or a rerun passes.

**For Hephaestus (GUI):** show `continue-nonexact` as "Continue (not exact)", never "Resume"; see the CONTRACT continuation table.
