# Showcase guide

The showcase is a small website about the project. Its public pages are for people who are not engineers. Its **Engineering** section holds the method, graphs, settings and data for a technical audience. It is separate from `panda_app`, which stays the tool for training, testing and exporting.

## Open it

Double-click `showcase/Open showcase.cmd`, or open `showcase/dist/index.html` in Edge, Chrome or Firefox. It needs no MATLAB, no installation and no internet. To give it to someone, send only `index.html`. All pages are inside that one file.

## Pages

| Page | What it shows | Data |
|---|---|---|
| Home | The robot, the job and links to the other pages | SAC on final test route 1 |
| How it learned | The agents at 9 moments of training each | Saved copies, run in MATLAB on development route 201-002 |
| The race | The three controllers together | The 90 runs of the final test |
| Results | Four questions, then which controller fits which job | `episodes.csv`, `success.csv` and `paired.csv` |
| Try it yourself | 1 to 12 points of your own, SAC or TD3, final or early copies | The saved networks, calculated in the browser |
| Engineering: Overview | Final numbers and limits | Final test |
| Engineering: Method | Task, inputs, reward, network, controllers and stages | Locked settings |
| Engineering: Training | Seven graphs, attempts by stage and how the final copies were chosen | Every practice attempt of both main runs |
| Engineering: Replay | 120 test runs, step by step, with six linked graphs | Final test (90 runs) and development test (30 runs) |
| Engineering: Compare | Any two saved tests, with a fairness note | The same two tests |
| Engineering: Settings | 26 settings with meaning and reason | The app's own setting cards |
| Engineering: Data | Tables with sorting, filters, CSV and JSON | All of the above |

Each page has its own address, such as `index.html#/engineering/training`, and the browser Back button works.

These jobs stay in `panda_app`: starting or stopping training, recording new tests, opening code in MATLAB, exporting MAT files, and IK on your own points.

## Present it

Click **Present** at the top right and choose:

- **Present the story:** 8 steps for any audience.
- **Present engineering:** 7 steps through the Engineering pages, for the course presentation.

It starts at the page you are on.

| Key | Action |
|---|---|
| Right or Page Down | Next step |
| Left or Page Up | Previous step |
| Down, Up | Next and previous step in the story. In engineering they scroll the page |
| Escape | Back to the normal page |

While a slider, list or number box is selected, the arrow keys move that control. On a selected graph, Left and Right read its values. Click an empty area to use them for the steps again.

The final test was not run again for this site. Only its saved files are read.

## How the browser copy was checked against MATLAB

| Check | Result |
|---|---|
| Hand position, 1,000 random poses | Largest difference 4.4e-16 m |
| Network output, 1,000 inputs per agent | Largest difference 5.1e-6 of the largest action |
| 20 full development runs | Same outcome, waypoints and number of steps |
| Self-collision, 2,200 poses | 2,199 agree |
| 18 saved networks, 60 inputs each | Largest difference below 1e-5 of the largest action |
| 12 sets of hand-placed points, including failures | Same outcome, points reached and number of steps as `appPlayground.m` |
| Seven training graphs, both agents | Equal to `appTrainData.m` |
| Six comparisons, one of them unfair | Same ten measures and note as `appCompareTests.m` |
| 120 replays | Return, time, final error and points match the saved CSV files |

The one collision difference is a pose where two links are about 7 nanometres from touching. MATLAB reports contact and the browser does not. It is a rounding tie, and Abdullah accepted it on 27 December 2026.

## Limits to mention when presenting

- It is a simulation study. No physical robot was used.
- SAC and TD3 were trained once each, so the results describe these two trained agents.
- Training graphs show practice with random exploration. They are not test results.
- The reward weights came from earlier TD3 experiments, so the shared reward may favour TD3.
- IK was the most accurate and the fastest. SAC was the smoothest.
- In "Try it yourself", moves longer than 16.5 cm are outside the practised range and may fail. TD3 can also fail when the first point is very close to the start. MATLAB gives the same failure.

## Rebuild it

Needed only after changing the site or its data. Use a copy of `showcase` outside any synced folder, because installing adds thousands of files.

1. If the data changed, run these in MATLAB after `startup`: `export_showcase("runs")`, `export_showcase("robot")`, `export_showcase("checks")`, `export_showcase("training")`, `export_showcase("tests")`, `export_showcase("stages")` and `export_showcase("appchecks")`. Run "stages" after "runs". They write into `showcase`, so copy the folder after this step.
2. In the copied folder, run `npm install`, `npm run check` and `npm run build`.
3. Copy `dist/index.html` back to `showcase/dist`.

`npm run mesh -- <folder with the .dae files>` rebuilds the robot shape from the imported Franka files. It is not needed for normal edits.
