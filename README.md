# Franka Panda sequential waypoint reaching

MCT464 project for a seven-joint Franka Panda. The point between the fingertips visits four sampled positions in order and holds each within 2 cm for 0.5 s. SAC, TD3, and the conventional IK baseline all use the same kinematic transition, safety checks, and evaluator.

## Run locally

Use MATLAB R2026a (the version used for the retained results) with Robotics System Toolbox, Reinforcement Learning Toolbox, Deep Learning Toolbox, and the robot library providing `frankaEmikaPanda`. Open MATLAB in the repo root.

```matlab
run_all
```

This checks the robot, RL interfaces and task evidence, examines workspace manipulability, and opens an interactive saved-episode figure with status, playback controls and an optional workspace overlay. Matching local outputs are reused. It performs no training, video recording or publishing. Read [the output guide](output/README.md) to understand the figures, CSV columns and cached evidence. Open `config/projectConfig.m` to review settings before changing values.

Training is separate: `train_agent("sac")` or `train_agent("td3")` uses the existing 600-step development mode. The Progress 4 agents each used 300,000 steps. The instructor has not yet confirmed that budget. The final 30-case seed (301) has been used once and must not guide any further tuning. The current native evidence was generated on MATLAB R2026a Update 5.

## Ownership

| Member | GitHub | Owns | Progress evidence written by the owner |
|---|---|---|---|
| 1 | ahmed-211 | `src/robot`, `src/controllers` | FK, frame, safety, IK results |
| 2 | nada-morgan7 | `src/env` | RL formulation, waypoint behavior, scripted checks |
| 3 | HamzaAlabiad | SAC in `src/agents`, shared training runner | SAC justification, stage curves and failure diagnosis |
| 4 | Abdullah-Youssef12 | TD3 in `src/agents`, training reproducibility | TD3 justification, matched run, method comparison |
| 5 | yousef604 | `src/evaluation` | Sampling, reset evidence, baseline and comparison metrics |

Each contribution includes the owner's implementation or formulation, its check command, and its written evidence. Open a short branch off `main`, submit a PR against its milestone issue, and have the designated teammate review it before merging. Shared config changes require review by the consumers named in the issue.

Progress lead / verifier pairs are 1/5, 2/4, 3/2, and 4/1. The verifier reproduces the acceptance checks from a fresh checkout before the lead publishes the exact tagged commit and one release bundle. Large outputs go in release assets with the run metadata.

- [Progress 1 formulation and report](docs/progress/progress-1.md)
- [Acceptance checklists for Progress 2 through 4](docs/progress/acceptance.md)

## Course inputs

The configuration now follows the recovered local starter and submitted styled Progress 1 report for the task box, nominal pose, fingers, 400-step horizon and ±0.01 rad increments. The shared observation has 20 entries, with dwell and remaining time expressed as fractions. The remaining-time input is held at 0.75 or above (`cfg.clockFloor`); the true 400-step limit is unchanged. Final success retains active index 4 and dwell 10. The existing positive reward weights remain provisional test settings. Valid transitions use the report's raw squared action-change term, and safety failures receive only the failure reward.

Run `checkRobotSetup(projectConfig)` for current FK and collision diagnostics. MATLAB R2026a Update 5 is available locally. The recovered milestone document is named `Progress Robotics.pdf`, and the available starter is `panda_rl_starter_code.m`. The differently named files cited in the submitted report still need identity confirmation. The final evaluation seed was used once, on 27 December 2026. Environment validation uses separate validation and baseline seeds.

The collision convention skips parent-child collision pairs plus the overlapping fixed `panda_link7` / `panda_hand` collision meshes. Checks against the rest of the robot remain active. The sampled route witnesses use only FK and collision checks outside the policy. Only the IK baseline calls inverse kinematics.

## Progress 2 additions

The [working update](docs/progress/progress-2.md) records actual local results, choices and evidence. For the imported official Panda model, run `show_robot(projectConfig)`. Run `analyze_workspace` for FK workspace samples and translational manipulability. Simulink is parked under ignored `archive/simulink/` and is outside the active workflow. These commands perform analysis or validation without learning updates.

## Progress 4 results

SAC, TD3 and the IK baseline ran once on the same 30 unseen routes, with frozen controllers. Values are means over 30 routes.

| Metric | SAC | TD3 | IK |
|---|---:|---:|---:|
| Routes completed | 30/30 | 29/30 | 30/30 |
| Final error (mm) | 5.5 | 12.2 | 2.1 |
| Simulated time (s) | 4.98 | 7.64 | 4.31 |
| Squared action change (rad²) | 0.0023 | 0.0240 | 0.0038 |
| Joint-limit or collision endings | 0 | 0 | 0 |

This is one training run per agent, in simulation. See [the Progress 4 report](docs/progress/Progress-4-Report.pdf) ([Word version](docs/progress/Progress-4-Report.docx)), [the protocol and all results](docs/progress/progress-4-protocol.md) and [the saved evidence](docs/progress/evidence/progress4/README.md). The final test used MATLAB R2024b Update 5.

## Try the trained agents in the app

```matlab
startup
panda_app
```

One window shows SAC, TD3 and IK: training graphs, replays of every saved test route, waypoints you place by hand, comparisons, background tests and new training runs. See [the app guide](docs/progress/app-guide.md). It is adapted from Ahmed's TD3 workstation.

## Show the project to anyone

Open `showcase/dist/index.html` in a browser. This website explains the task, the training and the final comparison in plain language, with the 3D robot and a page to try SAC and TD3. Its Engineering section has the method, training graphs, step-by-step replays, comparisons, settings and data tables. It works offline without MATLAB. See [the showcase guide](docs/progress/showcase-guide.md).

## Where the code lives

- `src/env/`: the task itself: reset, step, observation and RL wrapper. Reward, dwell and termination are in `taskStep.m`.
- `src/robot/`: reference kinematics, safety and imported appearance.
- `src/evaluation/`: case sampling, one-episode rollout and shared comparisons.
- `src/agents/` and `src/controllers/`: SAC/TD3 factories, frozen policy adapter and conventional IK controller.
- `src/evidence/`: output folders, metadata and source/file hashes for reuse.
- `scripts/running/`: validation, evaluation and workspace analysis commands.
- `scripts/visualization/`: robot images and live episode animation.
- `scripts/app/`: the SAC, TD3 and IK app.
- `showcase/` and `scripts/showcase/`: the project website and its MATLAB data export.
- `scripts/training/`: explicit training command; `run_all` never trains.
- `config/` and `tests/`: visible settings and assertions.

`startup` adds only these active trees. Imported meshes and their license remain in the repository so a fresh clone can display the Panda. Report figures and FK data are tracked; machine-specific review notes, JSON receipts, raw runs and parked experiments are ignored.

## Random scenario runs

```matlab
startup
folder = random_runs(5,5);             % Show the total reward graph when finished.
folder = random_runs(5,5,Show=false);  % Save the same batch with all figures hidden.
```

Each shuffled group of five tries success, an interrupted-hold timeout, a joint limit, self-collision and a plain random policy. Every episode uses a newly sampled case and the real task reset/step. Success varies pacing along the checked route; the limit drive varies joint and direction; the other drives use seeded hold lengths, collision goals or random actions. The requested scenario can end differently: the log and graph colours show the actual termination. These are demonstrations, not trained-agent performance results. The same seed and settings reproduce the numerical traces; timestamps and output folder names differ.

The folder contains one trace and separate reward/return PNGs per run, `runs-log.csv`, the exact cases and drive plans, metadata, and `total-return.png` overlaying all returns against simulated time. See [the output guide](output/README.md#random-scenario-batches) for the columns.

In the replay, **Randomize** runs one new scenario, adds it to **Random baseline / session**, and opens or refreshes the total graph. Further presses append to the same session folder. The replay pauses at the new reset, ready for Play. Only pressing this button creates a random session; it never writes into the validation being viewed. A new replay window starts a separate session. `checkRandomRuns(runs.validation)` checks a small fixed-seed batch and the button after `runs = run_all`.
