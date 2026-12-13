# TD3 app: next changes for review

Plan only. Implement after the user has seen and agreed this page. Keep the six tabs and use saved records; training, reward, safety and shared configuration stay outside this GUI job.

**Configure.** Basic keeps name, purpose, budget and frequently changed settings; the rest goes in Advanced. Recorded presets each get a one-line explanation. Selecting previews; **Apply preset** changes next-run settings. Use **Check settings**, **Start training** and **Run a short check**, retaining backend validation and confirmation. Add **Open this file in MATLAB** and **Show in code** at the relevant file/setting. Explain smoke as the fixed 600-step check and dev as development training; preserve internal modes.

**Train.** Show state, steps/budget, stage and elapsed time, then success rate, waypoints reached, failures by recorded type and speed. Keep all graph choices visible as buttons. Define each window/denominator, including mixed start waypoints and short episodes; distinguish training from frozen tests. Derive speed from recorded steps/time; missing values stay unavailable. Move raw Return/Learning/Events/Episodes tables to export.

**Observe.** Keep replay, transport, speed, camera and waypoint status. Explain that training attempts include exploration noise; tests use the policy alone without exploration or learning. Remove Recorded frame details and About checkpoints. Make default 3D rotation faster independently of playback speed. Replay already calls `pandaVisualModel.m`: inspect it first. Use real meshes from `loadrobot('frankaEmikaPanda')` through a GUI-local visual model; verify joint order, base and tool frames. Shared helper edits need separate scope. Optional workspace/manipulability overlays stay off by default. Reachability/Jacobian sampling costs CPU, memory and initial computation time: compute/cache on request, expose resolution/cancellation, and never recompute during playback or on a hidden tab.

**Diagnose.** Replace symptom/evidence search and Continue/Investigate/Stop with **What went wrong?** and **What to try next**. Link recorded failures/trends to saved replays. Each suggested experiment names a metric to check; hypotheses stay suggestions, with no automatic tuning.

**Compare & tune.** Show differing settings and four matched-test metrics: success rate, waypoints completed, failures by type and median final error. Identify case set, checkpoint and budget; flag unmatched tests. Open saved files for full detail. Copying settings prepares the next run; Start remains explicit.

**Evaluate & export.** Export every available saved configuration, episode/learning/event table, checkpoint record, test result and trace in CSV, JSON and MAT. Preserve IDs, units, missing values and source/config provenance. Plan a GUI-local exporter: the adapter has no export API. Export must not launch evaluation or training.

Before release: saved-data regression including all ten Run 5 test replays; unchanged source records; matched before/after idle CPU intervals; user review of the six tabs. Missing data stays visible as missing.
