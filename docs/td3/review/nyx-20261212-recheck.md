# Nyx: TD3 backend recheck, 12 December 2026

## Findings first, in original severity order

| Original finding | Recheck | Disposition |
|---|---|---|
| B1 — submission evidence | **partly** | Run 1 completion and frozen evaluation are now supported by retained records; stage-curve inspection remains unverified in this restricted recheck. |
| B2 — misleading exact-resume label | **cleared** | Mid-stage/stop and changed-code continuations have an explicit non-exact kind. |
| S1 — replay reward mismatch / inherited overrides | **partly** | New checkpoints reject reward changes and options are rebuilt; legacy checkpoints can still bypass the effective-reward comparison. |
| S2 — background continuation preflight | **partly** | The implementation is repaired; the real background launch/stop/continue test remains explicitly unrun. |
| S3 — folder overwrite / lock race | **cleared** | Atomic exclusive lock and matching, unused launch-folder checks are present. |
| S4 — inconsistent error checkpoint | **cleared** | Errors produce a non-resumable dump and preserve the last promoted checkpoint. |
| S5 — config/source identity | **cleared** | New records contain config, code and case identity; evaluation checks task compatibility. Legacy limitations remain disclosed. |
| S6 — missing inspector helper | **cleared** | The helper is now local and self-contained. |
| N1 — contract/API mismatch | **partly** | The main APIs and folder paths agree; one evaluation-geometry filename claim still disagrees. |
| N2 — default noise explanation | **cleared** | Standard deviation and minimum are now distinguished. |

### B1 — partly: the missing run and evaluation now exist in retained evidence

**Locations:** `docs/td3/TUNING.md:66`, `docs/td3/TUNING.md:76`, `../notes/td3-workstation-20261211/runs/full-run-log.md:66`, `docs/td3/evidence/native-20261212/telemetry-final-042312.log:2`, `docs/td3/evidence/native-20261212/frozen-evaluation-042044.log:9`.

The original placeholders have been replaced. The observer records Run 1 completing 300,000 steps / 764 episodes, with 15 training waypoints and no successes. The retained telemetry check passes. The frozen evaluation log records ten seed-201 cases, zero successes, zero waypoints and zero violations, exit code 0. The observer's per-case table and TUNING report agree on median final error 0.0985043 m. The observer explicitly distinguishes reconstructed later stage boundaries from live observations after its monitoring gap; that is honest evidence handling.

The backend reply's `B1 is still pending` at `docs/td3/review/claude-reply-20261212.md:18` predates these records. It is no longer an accurate description of the missing numeric run/evaluation evidence. I did not inspect Run 1's actual stage curves, final artifacts or CSVs because this recheck forbids access to `output/`; those artifacts are referenced rather than independently revalidated here. **Remaining action:** inspect/retain all stage curves and reconcile the final submission package with the selected run. Run 2 does not invalidate Run 1's evidence, and its result must remain pending until completed and evaluated. This is an evidence-verification remainder, not a claim that the curves are absent.

### B2 — cleared: continuation wording now matches the demonstrated limitation

**Locations:** `src/td3/td3Continuation.m:23`, `src/td3/td3Continuation.m:34`, `scripts/td3/td3_train.m:106`, `scripts/td3/td3_train.m:109`, `tests/td3/checkTD3Checkpoints.m:39`, `docs/td3/CONTRACT.md:265`.

Only a stage boundary with matching settings, effective config and TD3 digest receives `resume`; other same-config continuations receive `continue-nonexact`. Changed settings/config use `warm-start`. Parent counters are recorded separately. The contract says “Continue (not exact)” and limits the stage-boundary equality evidence to the short defaults check. The checkpoint test now asserts the label. This clears the misleading-label finding; it does not establish exact continuation for every tuned configuration.

### S1 — partly: legacy checkpoints still permit an unknown reward history

**Locations:** `src/td3/td3Continuation.m:15`, `src/td3/td3Continuation.m:16`, `src/td3/td3Continuation.m:25`, `src/td3/td3ApplyOverrides.m:34`, `scripts/td3/td3_train.m:129`.

For new checkpoints, differing overrides or effective rewards are rejected before a run folder is created. Warm-start options are reconstructed from `rlTD3AgentOptions` defaults plus the requested overrides, so removed overrides no longer silently persist. The corresponding cases are covered by `tests/td3/checkTD3Continuation.m:47` and `:56`.

**Remaining failure:** when `ck.configuration` is missing, the effective-reward comparison is skipped. Equal `rewardOverrides` then allows a buffer-preserving warm start even if `projectConfig().reward` changed since that legacy checkpoint was written. The shared-source fingerprint excludes projectConfig (`src/evidence/sharedSourceFingerprint.m:7`), so it cannot catch this. Calling the operation warm-start discloses a reset of counters, but does not make mixed-reward replay valid. **Fix:** recover and verify the parent's effective reward from its saved run record, or refuse buffer-preserving continuation when that reward cannot be established; an explicitly recorded empty-buffer restart is another valid route. The reported new-checkpoint reward test does not cover this legacy case.

### S2 — partly: code repaired, background integration test pending

**Locations:** `scripts/td3/td3_preflight.m:23`, `scripts/td3/td3_preflight.m:43`, `scripts/td3/td3_launch.m:9`, `tests/td3/checkTD3LaunchContinue.m:6`, `docs/td3/review/claude-reply-20261212.md:18`.

Preflight now forwards the whole spec through `td3Revalidate`, applies reward overrides to its compatibility config and invokes the same `td3Continuation` rule as training. The obsolete blanket rejection is gone. The real launch → stop → continue → background-evaluate test exists, including parent-step/budget checks. The backend explicitly says it has not run. **Remaining action:** the runner executes this test when the active long run permits it and retains its result. Blocking continuation tests and GUI draft checks do not substitute for that worker-process path. I did not execute it.

### S3 — cleared: run ownership and old evidence are protected

**Locations:** `scripts/td3/td3_train.m:27`, `scripts/td3/td3_train.m:38`, `scripts/td3/td3_train.m:47`, `scripts/td3/td3_train.m:49`.

An explicit RunFolder requires a saved launch spec. Ownership uses atomic `createNewFile`; every existing lock, including a stale one, is refused. Under that lock, the saved spec must match and existing run data/checkpoints/emergency output cause refusal before CSV initialization. A completed/crashed run can no longer be reused through the previous path. Continuation writes a new folder. A crash leaving a stale lock therefore preserves evidence instead of granting takeover.

### S4 — cleared: failure dumps cannot masquerade as checkpoints

**Locations:** `scripts/td3/td3_train.m:209`, `scripts/td3/td3_train.m:218`, `scripts/td3/td3_train.m:227`, `tests/td3/checkTD3Continuation.m:73`.

The catch block no longer calls the checkpoint saver. It attempts an `emergency/` dump marked `resumable=false`, leaves the promoted checkpoint/manifest path alone, guards secondary logging/state failures and rethrows the original exception. The fixture exercises a post-train plot failure and refusal of the dump as a continuation source. That fixture does not simulate every mid-callback/disk failure, but the previous unconditional promotion has been removed.

### S5 — cleared for new records; no retroactive provenance claim

**Locations:** `scripts/td3/td3_train.m:55`, `scripts/td3/td3_train.m:163`, `scripts/td3/td3_train.m:354`, `src/td3/td3SourceSnapshot.m:6`, `src/td3/td3SourceSnapshot.m:17`, `src/td3/td3Continuation.m:27`, `src/td3/td3CheckIdentity.m:11`, `scripts/td3/td3_evaluate.m:23`.

New runs copy the backend/config source and retain per-file hashes, a digest and source status/diff. Checkpoints store effective config, TD3 digest and per-stage case digests. Config differences cannot receive the same-config resume label; changed backend code receives an explicit non-exact continuation. Both policy and checkpoint evaluation paths now pass through the run-config/shared-task identity check before measurement. Evaluation records both TD3 digests rather than silently implying identical backend code. Case identity is recorded as stages are generated; it is not an independent cache-integrity test.

Old checkpoints without config are explicitly labelled warm-start, and an absent historical source digest is reported as “not recorded”; the fixes do not reconstruct unavailable historical source. The remaining unknown-reward replay problem for those checkpoints is S1 above.

### S6 — cleared: inspector dependency restored

**Locations:** `scripts/td3/td3_inspect.m:22`, `scripts/td3/td3_inspect.m:61`.

Both actor and critic calls now resolve to the local `describeApprox`, which obtains the model, learnable count and layer list. The backend reports a successful clean-path native inspector at `docs/td3/review/claude-reply-20261212.md:18`. The retained 01:53 failure log is historical, before this fix; I did not rerun MATLAB or independently obtain a new inspector report.

### N1 — partly: main interface reconciled, one filename still wrong

**Locations:** `docs/td3/CONTRACT.md:169`, `docs/td3/CONTRACT.md:183`, `docs/td3/CONTRACT.md:241`, `docs/td3/CONTRACT.md:244`, `scripts/td3/td3_evaluate.m:43`.

The contract now describes the real source-path evaluator, separate evaluation folder, optional launch folder, and replay header as authoritative. Blocking evaluation evidence and unrun background evaluation are distinguished. However, line 183 still says evaluation folders hold `cases.json`; the evaluator saves `cases.mat` with `cases` and `cfg`, and `evaluateCases` does not create JSON geometry. The API table correctly says `cases.mat`. **Fix:** change the line-183 claim to the actual MAT geometry/config file. A consumer following the remaining JSON claim can still look for a nonexistent file.

### N2 — cleared: noise value and floor separated

**Location:** `docs/td3/TUNING.md:70`.

The explanation now identifies exploration standard deviation as approximately 0.316 rad, decay zero and minimum 0.1 rad. This agrees with the baseline evidence checked in the first review.

## What was checked and limits

This was a targeted recheck of all ten original findings against the current files, the backend reply, relevant continuation/launch/checkpoint tests, updated contract/tuning/speed text, retained native logs and the observer's full-run note. The reply reports native continuation/defaults/lock/emergency/identity checks passing in its fixes worktree; those are attributed reports, not tests executed by Nyx. Its unmerged-worktree wording is historical: the fixes are present in the current files, but the relay's four commit IDs and ancestry were not verified because Git was forbidden.

The original fairness/safety review remains the baseline; I did not repeat the f7e0d6d diff or claim a fresh audit of unchanged shared files. No code here was executed, including the source-snapshot helper that itself invokes Git. No MATLAB, training, evaluation, GUI or background worker was started. No file under `output/` was opened, listed or modified. Only this note was written. Run 2 remains outside this inspection.

Current scoped source/document snapshot: 39 files, SHA-256 `5be7e98f2f9df94021ee5145b8307ce9c818734d313d83a82410974595533795`, over sorted relative paths and raw bytes of top-level MATLAB files in `src/td3`, `scripts/td3`, `tests/td3`, plus `CONTRACT/GATE0/SPEED/TUNING.md` (path, NUL, bytes, NUL per file). This identifies the inspected scope; it is not a Git commit or the runtime source digest of either run.

## Three-line summary

6 findings cleared; 4 partly cleared; none wholly unchanged.
Remaining: legacy reward replay, native background workflow, stage-curve verification, one contract filename.
Run 1 completion/evaluation evidence is retained; Run 2 and output were untouched; no submission approval is implied.

## 91476ce

Reviewed `git show 91476ce873dc5dbfe9dff23c5b18fae548d3ee41`; line references below are to that commit. This section supersedes the S1/N1 statuses above.

- **S1 — cleared.** `src/td3/td3LoadCheckpoint.m:34` recovers a legacy checkpoint's effective reward from its parent run record; `:43` reads that record and `:44` requires its runId to match the checkpoint. Missing/unreadable/unusable records leave the reward unknown. `src/td3/td3Continuation.m:19` uses the recovered reward, `:22` refuses an unknown reward, and `:25` compares the full effective reward even without checkpoint config. Thus a changed shared reward cannot silently reuse legacy replay through the reviewed path. `tests/td3/checkTD3LegacyReward.m:12`, `:18`, `:20` and `:27` cover recovery, same-reward warm-start, changed/unknown reward refusal and a mismatched parent run record. The backend reports native passes; I inspected the test without executing it.
- **N1 — cleared.** `docs/td3/CONTRACT.md:183` now correctly identifies evaluation geometry as `cases.mat`, containing `cases` and `cfg`, consistent with the evaluator checked above.

Updated disposition: 8 cleared; B1 stage-curve verification and S2 native background workflow remain partly cleared.
Only this note was appended; Git reads only, no MATLAB execution, and no access to or changes under `output/`.

## evidence 06:05

This section supersedes the remaining B1/S2 statuses above.

- **S2 — cleared.** `docs/td3/evidence/native-20261212/S2-launch-continue-055717.log:10` identifies the stopped parent and checkpoint `ckpt-0000020`; `:12` identifies the separate continuation, `:13` records `continue-nonexact`, `:14` records passing continuation preflight, and `:15` identifies the background evaluation. The command exits 0 with PASS at `:19`. The invoked test asserts stopped status/checkpoint (`tests/td3/checkTD3LaunchContinue.m:12`), completed continuation, parent-plus-continuation budget and final policy (`:22`, `:25`), then completed ten-case background evaluation/index output (`:29`, `:31`). The observer corroborates the 600-step total and ten-case result at `../notes/td3-workstation-20261211/runs/full-run-log.md:359`. The elapsed 120.827 s is qualified by overlapping independent MATLAB work (`S2-launch-continue-055717.log:22`); it is not an isolated throughput measurement. I inspected this evidence without rerunning the native test.
- **B1 — cleared.** `docs/td3/evidence/native-20261212/B1-stage-curves-0604.md:8` identifies both runs' inputs; `:38`, `:49`, `:64` and `:75` begin the per-stage summaries, return landmarks, finite-loss summaries and 10k-step bins. I independently read both runs' episodes/learning CSVs and viewed all six saved stage PNGs. All **78 numeric table rows** agree at the published precision, and all **10 authorized CSV/PNG hashes** match the fingerprints at `:142`. Episode/learning keys align; global steps strictly increase; cumulative learning calls do not decrease; each run contains 300,000 transitions with stage endpoints 60k/90k/150k. Run 1 has 764 episodes / 74,155 learn calls; Run 2 has 768 / 74,583. The return plots visually agree with the CSV extrema, stage-step positions, trailing-ten means and endpoints. The completed-run/frozen-evaluation evidence already reviewed above is supplemented by Run 2's retained completion/evaluation account at `../notes/td3-workstation-20261211/runs/full-run-log.md:319` and `:337`.

The evidence does not imply successful task learning: stage waypoints are 15/0/0 and 66/0/0, with Run 2 regressing at its stage-1 tail. Both frozen evaluations remain 0/10 successes. The runner discloses that the saved figures show return only; waypoint, minimum-error and loss trends are CSV evidence, not additional saved plot panels (`B1-stage-curves-0604.md:14`). Separate y-axis scales must not be used to imply improvement. These limitations are reported rather than hidden and do not leave the original missing-evidence finding open.

All 10 original findings are now cleared within this review's scope; this is not submission acceptance or proof of exact continuation for every configuration.
Only this note was appended; no Git writes or MATLAB runs, and output access was limited to the two authorized runs' CSVs and six plots without modification.
