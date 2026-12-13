# TD3 workstation: a short walkthrough

Open MATLAB in the repo root, then:

```matlab
startup
td3_workstation
```

The window takes about 30 s to open and about 20 s to switch runs, because it reads every saved run. Nothing trains or evaluates until you press a button that says so.

## The header
- **Run**: pick a saved run. Names are human ("Run 5, continued to 300k · 13 Dec 03:53 · joint-limit barrier"). Tick **Show test runs** to include smoke and dev checks.
- **Checkpoint**: which saved policy Evaluate uses; empty means the finished `policy.mat`.
- **Reload saved runs**: rereads disk (nothing refreshes on a timer).
- Under the header: the run's state in one coloured word (green completed, blue running, red failed, grey stopped).

## The five tabs
1. **Configure**: pick a preset and **Apply preset**, or edit the *Next run* column of the settings table. Click a row to see its units, meaning and valid range in **Setting help**. **Start new run** checks the settings, then asks before launching. **Run a short check** loads the 600-step smoke preset and does the same. **Open in MATLAB** / **Show in code** take you to where a setting lives. Seed 301 stays locked.
2. **Train**: seven graph buttons (Return, Success, Waypoints, Failures, Speed, Final error, Learning) with three one-line highlights under the graph, the recorded run status, and **Stop run**.
3. **Observe**: pick a saved trace (a noisy training episode or a greedy test case) and press **Load saved trace** once; it greys out while loading and reads "Loaded" when done. Then Play/Step/Back. The 3D Panda shows W1–W4 as active/pending/done, with the error trace beside it.
4. **Compare & Tune**: choose Run A and Run B and one saved test each. The frozen test metrics sit side by side with a green/red line saying whether the tests are comparable, and a table lists only the settings that differ. **Copy Run A settings to next run** starts the one-change workflow.
5. **Evaluate & Export**: **Evaluate development cases** runs a frozen greedy test in a background MATLAB. The table lists each test of the run (successes, waypoints, median final error). **Open cases file** opens the selected test's per-case CSV. **Export recorded evidence** writes CSV, JSON or MAT with SHA-256 hashes.

## What was checked (13 Dec, R2026a Update 5)
- Part B installed over td3-workstation 04f1114 after all 13 baseline file hashes matched.
- `checkcode`: 0 messages over `scripts/td3/gui`. Self-checks pass: style, run 5, app redesign, GUI (logs: `docs/td3/evidence/part-b-20261213/checks-4.log`, and `checks-5.log` after the reward-source fix). These use saved data and temporary fixtures, not a fresh training run.
- Replay was checked on one saved test case (eval 101828-994, case 1) and one saved training episode (300k run, episode 1440; that run's traces start at 1440).
- Compare now also requires the same evaluator code (`identity.currentTd3Digest`); otherwise it says "runtime equivalence unverified". The real pair 000840-789 vs 101828-994 is correctly unmatched (b4e6c32d vs b879844b).
- The **Observe** robot uses the project's official Franka meshes (`pandaVisualModel`, `assets/franka_description/visual/*.dae`: white casing, dark fingers), the same as `td3_replay`, `animate_episode` and `show_robot`. The stock `loadrobot` model is no longer used; the app self-check asserts it.
- Every Settings card's **Open source** maps to a named file and token; only "evaluate every" has none (training runs no scheduled checks), and the app says so. The two reward cards open the TD3 override in `td3_train.m` and say that the run's values (300k run: 50 per metre, 10 per waypoint) come from its recorded `rewardOverrides`, while `projectConfig.m` holds only the shared defaults (20 / 4).
- Nyx's Part B review and recheck: `docs/td3/evidence/part-b-20261213/REVIEW-NYX-PARTB.md` and `REVIEW-NYX-PARTB-RECHECK.md`.
- Every tab, all seven graph buttons and a trace replay were driven in a visible window with the 300k run selected: no errors, one figure and one timer at the end.
- 13 Dec cleanup (Ahmed: a basic, clean app): Diagnose tab, Basic/Advanced, checkpoint continuation, code/JSON boxes and bracket status text removed. `checks-6.log`: 0 `checkcode` messages, all self-checks pass. The short check is the 600-step smoke preset: validate 0 problems, preflight 0 fails of 15. Nothing was launched.
- Fixed during install: a missing comma that stopped `td3_workstation.m` from opening; the Evaluate/Compare lists crashed while a test was still running (no `eval.json` yet); JSON export wrote NaN tokens as null; four stale analyzer suppressions and an unused function.

## Known rough edges
- Slow open and run switch (above).
- A running test shows `<missing>` in the numeric columns until it finishes.
- The 300k run's tests carry "TD3 code changed since training": the evaluation code changed (04f1114) after the run started. The policy is unchanged.
