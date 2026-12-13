# Progress 3 · Franka Panda sequential waypoint reaching

[Report PDF](Progress-3.pdf) · [Editable Word report](Progress-3.docx) · [Tuning results](seed201/RESULTS.md) · [Full metrics](seed201/per-route.csv)

Approach 4 finished **10/10 seed 201 routes**, with **40/40 ordered holds**, 0.999 cm mean final TCP error and zero safety terminations or timeouts. This is a tuning result. Seed 301 is reserved for the final three-controller comparison.

## Reproduce the frozen result

Use MATLAB R2024b Update 5 with Robotics System Toolbox, Reinforcement Learning Toolbox, Deep Learning Toolbox and the robot model support files for the Franka Panda. Open the parent folder `sac` as the MATLAB Current Folder. Run just this command.

```matlab
verifyProgress3
```

The check regenerates the ten routes, compares their starts and targets, loads the bundled checkpoint through the standard loader, and compares the 49 shared trace columns against recorded values. It checks all four holds and ends with 1,393 evaluation steps. See [the captured run](regression.log). No optimization or replay writing is required. Avoid adding the history folder to the MATLAB path.

## Evidence for each requirement

| Progress 3 requirement | Where to check |
|---|---|
| Stages, settings, seeds and interactions | Report section 3 and appendix, [selected blocks](blocks.csv), [all campaign blocks](history/campaign.csv), [continuation manifest](history/manifest.json) |
| Learning curves | [One target](figures/stage1.png), [two targets](figures/stage2.png), [full routes](figures/stage3.png), [fourth target](figures/stage4.png), [consistent continuation](figures/stage5.png) and [episode data](episodes.csv) |
| Frozen tuning evaluation | [Route definitions](seed201/routes.csv), [traces](seed201/traces), [summary statistics](seed201/statistics.csv), [integrity checks](seed201/verification.json) |
| Failure modes, changes and outcomes | Report section 9, [development checks](history/checks.csv), [training history](../SAC-Handoff-for-Ahmed.md) |

## Recreate the figures from the supplied records

From this progress3 folder use Python 3 with NumPy, Matplotlib and SciPy. Run in a working copy as the commands regenerate output files. The optional first command reconstructs episode returns from the included reward and terminal arrays. The second command redraws all five curves. The last two audit traces and redraw the tuning figures.

```sh
python history/recover.py
python curves.py
python seed201/verify.py
python seed201/figures.py
```

The extraction in history/extractReturns.m used MATLAB allExperiences on three archived agents. The CSV exports store reward and terminal flag in replay order. Reconstruction matches episode end offsets, skips the logged hindsight insertions after each Stage 1 block and compares the last 1,500 rewards to the step log. The selected path uses blocks 04, 08, 10–13, 14–15, 16–21, 24–26, the first focused block and the continuation. Blocks 22 and 27 consumed steps outside this path. Block 23 logged zero. Eighteen partial episodes keep their steps and are omitted from completed-episode curves. Stage 4 starts of 4 are single-hold practice.

The history folder contains source snapshots for inspection. The original training, migration and extraction scripts reference the original experiment checkout, intermediate checkpoints and route banks. Those large intermediates are outside this frozen handoff. The portable entry point is verifyProgress3 in the parent directory.

## Accounting and scope

[Section 3 of the report](Progress-3.pdf#page=7) reconciles the 91,500 steps behind the selected weights with 199,000 steps spent on other trials. Both counts are included in the total. Across all experiments 290,500 are confirmed, with a separate 5,000-step reserve for an interrupted run. Under the provisional cap 4,500 remain. No new training was performed for this package. Stages 1–4 have recorded elapsed times. Stage 5 has no standalone elapsed timer. Matching the starter settings, common budget and comparison protocol with TD3 remains subject to team and instructor confirmation.

The original SHA-256 of the selected model is `0facb599c9a50d9bbab8ae692e5ee5a4ea601b87e394e1ab1cd423c963b92d66`. The parent manifest covers the entire review copy. Git line-ending conversion can change text-file hashes after checkout.
