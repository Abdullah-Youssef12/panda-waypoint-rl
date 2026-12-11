# Gate 0: TD3 preflight (11 Dec 2026)

Claude ran every step below on Ahmed's laptop. The raw logs are in `docs/td3/evidence/gate0/`. Ahmed hasn't reviewed or accepted any of it.

## Repository

| Item | Value |
|---|---|
| Repo root | `D:\University\Selected Topics in Robotics and AI MCT464\Reinforcement Learning Project\panda-waypoint-rl\` |
| Remote | `Abdullah-Youssef12/panda-waypoint-rl` |
| `main` | fast-forwarded to `origin/main` = `f7e0d6d` (merge of PR #22); the tree was clean before the switch |
| Work branch | `td3-workstation`, created from `f7e0d6d`; local only, never pushed |
| Shared-source fingerprint at f7e0d6d | `1140e635af0ddda6f4fef38007a9ed12488067b31b84c38f490bc8daa8855716` |

## MATLAB and machine

| Item | Value |
|---|---|
| Install folder | `C:\Program Files\MATLAB\R2026a` (`matlabroot`) |
| Version | `26.1.0.3346908 (R2026a) Update 5` |
| Licences (`license('test')`) | Reinforcement Learning, Deep Learning, Robotics System and Parallel Computing toolboxes: all 1 |
| Toolboxes used | Reinforcement Learning 26.1, Deep Learning 26.1, Robotics System 26.1, Statistics and ML 26.1, plus the full list in `gate0_inv.log` |
| Startup cost | `matlab -batch` cold start plus the TD3 build: about 43 s |
| CPU / RAM | Intel i7-13700H (20 logical cores), 15.7 GB |
| GPU | RTX 4060 Laptop, not used (agents run on the CPU by default) |
| Free disk on D: | 442 GB |

## Actual TD3 agent (`makeTD3`, R2026a defaults)

Source: `td3_inspect` (`scripts/td3/td3_inspect.m`), JSON in `evidence/gate0/td3-options.json`. The agent class is `rl.agent.rlTD3Agent`, and it is a **handle** object.

| Option | Value | Comment |
|---|---|---|
| Actor | `rlContinuousDeterministicActor`, 20 → FC128 → ReLU → FC128 → ReLU → FC7 → **tanh → scaling** | output is mapped into ±0.01 rad by the scaling layer; 20,103 learnables |
| Critics | 2 × `rlQValueFunction`: obs → FC, action → FC, concat → ReLU → FC → ReLU → FC1 | 36,737 learnables each |
| Exploration noise | Gaussian, mean 0, **std 0.3162**, std min 0.1, decay rate 0, limits ±Inf | in action units, which here are **rad**, against a ±0.01 rad bound |
| Target-policy smoothing | Gaussian, **std 0.4472**, std min 0.1, decay 0, clipped to **±0.5** | also rad |
| Actor / critic learn rate | 0.01 / 0.01 (Adam ε 1e-8, L2 1e-4, no gradient clip) | |
| Discount γ | 0.99 | |
| Mini-batch | 64 | |
| Replay buffer | **10,000** transitions | that's 25 full episodes; stage 1 alone is 60,000 steps |
| `LearningFrequency` | −1, so it learns at the end of each episode | |
| `MaxMiniBatchPerEpoch` / `NumEpoch` | 100 / 1 | |
| `NumWarmStartSteps` | 64 | |
| Policy / target update frequency | 2 / 2 | |
| Target smooth factor τ | 0.005 | |
| `ResetExperienceBufferBeforeTraining` | false (set by `makeTD3`) | the buffer carries across stages |
| `InfoToSave` | ExperienceBuffer, Optimizer, PolicyState, Target: **all false** | a plain `save(agent)` drops the buffer, the optimiser state and the target networks |

### What the probes measured (`probe1.log`)

1. **Exploration noise is 31.6× the action bound.** With the agent's own exploration policy (`getExplorationPolicy`, `rl.policy.rlAdditiveNoisePolicy`), **97.4%** of 7×200 noisy actions landed on the ±0.01 rad bound. MATLAB clips them to the action spec before the environment sees them (max |a| = 0.0100). So training behaves almost like random bang-bang control. By contrast, the untrained greedy actor gave max |a| 0.0052 rad, mean 0.0027 rad, and 0% saturated.
2. **Target-smoothing noise is also far larger than the bound:** std 0.447 rad, clipped at ±0.5 rad. If the smoothed target action is clipped to ±0.01 rad, as TD3 specifies, the critic target is computed at an almost random corner action. That last step is an inference from the options; Claude hasn't checked MATLAB's internal code.
3. **Few learning updates.** A 2-episode (800-step) probe showed 6 learn calls, 12 critic gradient steps (two critics) and 3 actor gradient steps. That's about floor(400/64) minibatches at episode end while the buffer was still small. With a full 10k buffer, at most 100 minibatches per episode-end are expected, so roughly 1 update per 4 env steps. Gate 1 measures the real ratio.
4. **The stop rule fires only at episode ends.** `StopTrainingCriteria="GlobalStepCount"` with a value of 600 ran 800 steps (2 × 400). That's why `train_agent` forces `done` at the stage budget. `StopTrainingCriteria="Custom"` is available in R2026a.
5. **`rlDataLogger` works:** `AgentLearnFinishedFcn` reports `AgentLearnCount`, `Critic/ActorGradientStepCount`, `CriticLoss` (one per critic), `ActorLoss`, `TDTarget` and `TDError`. So learning telemetry can be logged directly instead of being estimated.
6. **Throughput (first probe, includes JIT warm-up):** 800 steps in 11.9 s, about 67 env steps/s. Proper throughput gets measured before the development run.

**Decision for Ahmed (not taken).** Findings 1–2 are the main TD3-specific risk. Default noise in rad is the wrong scale for a ±0.01 rad action, and scaling it would be a TD3-only option change, for example exploration std ≈ 0.1–0.3 × bound. Under the brief, any option change is a named variant that needs Ahmed's approval. The backend supports such variants (`td3RunSpec(..., overrides=..., approvalNote=...)`) but doesn't apply them on its own. The Progress 3 baseline will train with the defaults unless Ahmed approves a variant.

## Regression baseline (before any TD3 code change)

Ran `matlab -batch` with `docs/td3/evidence/gate0/baseline.m` (log: `baseline.log`):

| Check | Result | Output |
|---|---|---|
| `validate_env(projectConfig)` | PASS: 20 valid resets, clipping and both constraint checks passed, 4 scripted traces passed; random ±0.01 rad policy 0/30 success, mean return −8.451. That matches the recorded Progress 2 value. | `output/validation-20261211-232123-296` (162.7 s) |
| `checkAgentInterfaces(projectConfig)` | PASS | `output/agent-interfaces-20261211-232432-632` (30.0 s) |
| `checkRobotSetup(projectConfig)` | PASS | 2.4 s |
| `checkRunEvidence` | PASS | 3.6 s |

**Not run:**
- `progress2_checklist` (long; it duplicates `validate_env`'s scope);
- `checkEpisodeReplay` and `checkRandomRuns` (they open figures; they will run at Gate 3 next to the replay adapter);
- `run_all` (unchanged; not needed for the baseline).

## Blockers and notes

- `train_agent` asserts each stage used its exact budget and saves `policy.mat` only at the end. A stop before then loses the agent. That gets fixed at Gate 2, with SAC behaviour unchanged.
- `sharedSourceFingerprint` hashes `scripts/training/train_agent.m`. Any edit there changes the fingerprint that final evaluation compares between SAC and TD3. Both agents would then have to be trained after the edit; none has been trained yet.
- The default `InfoToSave` is all false, so checkpoints must turn it on explicitly to keep the buffer, optimiser and targets (Gate 2).
- The team ownership table still shows Ahmed on robot model / FK. Left untouched on purpose.
