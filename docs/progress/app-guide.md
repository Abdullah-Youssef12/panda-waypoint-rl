# Panda app guide

Adapted from Ahmed's TD3 workstation (branch `td3-workstation`). It now works with the Progress 4 SAC and TD3 agents and the IK controller, in MATLAB R2024b.

```matlab
startup
panda_app
```

Choose a controller under **Run** at the top. The first three entries are the final SAC agent, the final TD3 agent and IK. The final agents open on their frozen policy; **Checkpoint** switches to any other saved policy. Tick **Show test runs** to see pilots and short checks.

| Tab | What you can do |
|---|---|
| Configure | Choose a preset, edit settings with their explanation, start training in the background |
| Train | See return, success, waypoints, failures, speed, final error and smoothness; stop a background run |
| Observe | Replay any saved test route with play, step, speed, camera and drag to rotate |
| Waypoints | Click 1 to 12 points in the blue box and watch the chosen controller drive through them |
| Compare & Tune | Compare two saved tests and the settings behind them; copy a run's settings to a new run |
| Evaluate & Export | Test the chosen policy on the 10 development routes; copy a run's evidence to a new folder |

## Good to know

- The app reads `output/`, which is not in Git. On another computer it needs a copy of that folder.
- Tests started here use seed 201, never the final seed 301. The recorded final test can only be replayed and compared.
- New runs are extra experiments. They do not change the final agents or the final test.
- Background work does not refresh the window. Press **Reload saved runs**.
- **Stop run** ends training within seconds and keeps the policies already saved. A stopped run cannot be continued.
- A main run with a new agent seed or budget first builds its practice routes, about 30 minutes.
- In Waypoints, legs longer than 16.5 cm are outside what the agents trained on. The app warns about them.

## Differences from Ahmed's version

- The robot is drawn by `appArm.m`, because `show` cannot draw into app axes in R2024b.
- The Learning graph (network losses) is replaced by Smoothness. The Progress 4 trainer did not record losses.
- Training episodes cannot be replayed, because their step-by-step traces were not saved. Test routes can.
- Runs made with the original workstation are not listed, because their format and action filter differ.

`checkApp` tests every tab without starting any training.
