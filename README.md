# Franka Panda sequential waypoint reaching

MCT464 project for a seven-joint Franka Panda. The end effector visits four sampled positions in order and holds each within 2 cm for 0.5 s. SAC, TD3, and the conventional IK baseline all use the same kinematic transition, safety checks, and evaluator.

## Run locally

Use MATLAB R2024b or a compatible release with Robotics System Toolbox, Reinforcement Learning Toolbox, Deep Learning Toolbox, and the robot library providing `frankaEmikaPanda`. Open MATLAB in the repo root.

```matlab
startup
show_robot
validate_env
evaluate("ik-smoke")
sac = train_agent("sac");
td3 = train_agent("td3");
evaluate("tuning",fullfile(sac,"policy.mat"))
```

The default training mode uses 600 steps per controller to check that the pipeline runs. These outputs are development evidence. Each run writes a timestamped folder in `output/`. The final 30-case seed is reserved for assessment.

For assessed work, update the settings from the course starter package, validate the approved configuration before training, and set `cfg.approved = true` only after team review and course confirmation. The current budget of 300,000 steps is provisional. Keep the same approved structure for both runs.

```matlab
validate_env(cfg)
sac = train_agent("sac","assessed",cfg);
evaluate("tuning",fullfile(sac,"policy.mat"))
% After settings are frozen, train the second method.
td3 = train_agent("td3","assessed",cfg);
evaluate("final",fullfile(sac,"policy.mat"),fullfile(td3,"policy.mat"))
```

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

The local robotics labs use `panda_hand` and Robotics System Toolbox's `inverseKinematics`. This repo uses those same interfaces for FK and the isolated IK baseline. The project-specific starter network sizes, collision utilities, IK template, exercise seeds, and confirmed budget are pending. The current workspace, seed values, reward weights, network width, and increment limit are development defaults in `config/projectConfig.m`. When the starter arrives, integrate the course values and utilities in the corresponding owned files and rerun validation.

The provisional model skips parent-child collision pairs plus the overlapping fixed `panda_link7` / `panda_hand` collision meshes. Checks against the rest of the robot remain active. The sampled route witnesses use only FK and collision checks outside the policy. Only the IK baseline calls inverse kinematics.
