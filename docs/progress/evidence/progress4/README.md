# Progress 4 evidence

Small copies of the saved local runs. The full `output/` folder stays out of Git because it holds about 7 GB.

| Item | What it is |
|---|---|
| `freeze.json` | SHA-256 of both policies, the IK controller and the shared source, written before the final test |
| `sac-main-401-…`, `td3-main-401-…` | Settings, every training episode, checkpoint scores on seed 101, and the selected frozen policy |
| `tuning-…` | Rehearsal on 10 routes, seed 201 |
| `final-…` | The one final test: 30 unseen routes, seed 301, three controllers, 90 trials |
| `final-…/TD3-301-024.csv` | Step-by-step trace of the only failed trial |

The joint paths of all 90 final trials are in `showcase/src/data/final.json`, and the website replays them.

Seed 301 has been used. Do not tune on it or run it again. To load a policy in MATLAB, copy the run folders into `output/`, run `startup`, then call `loadFrozen(policyFile, projectConfig)`. The final test used MATLAB R2024b Update 5.
