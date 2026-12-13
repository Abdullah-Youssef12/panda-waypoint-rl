# Nyx - TD3 Part C recheck, 13 December 2026

**FIX - one remaining P2 finding. Finding 1 clears; finding 2 is partially cleared.**

Reviewed `47dbb4c..5c927ab` on `td3-workstation`, HEAD `5c927ab202f15713ab43532cc26c58c52586510b`. Read the exact diff, current Waypoints implementation and header callbacks, the previous review, and supplied `checks-12.log`. Static review only: no MATLAB, simulation, evaluation or training was run. Run 6 was not accessed or changed. The tracked working tree was clean.

## Remaining finding

1. **P2 - Selected-agent changes still leave the previous agent driving the displayed arm.** `scripts/td3/gui/td3WaypointsTab.m:103` captures the run/checkpoint once. Line 106 disables only the Run button, and the playback loop at lines 117-121 never checks `selection()` again. The header's run dropdown remains active (`scripts/td3/gui/td3_workstation.m:27`); its callback refreshes the selected run and status. The checkpoint dropdown at line 31 likewise remains usable. During playback, select run B or another checkpoint: the header now identifies that selection while frames continue from run A / the original checkpoint. The run prefix added at line 124 appears only after playback and does not identify the checkpoint. This leaves the selected-agent part of original finding 2 open.

   **Fix:** retain the selected run/checkpoint pair and either prevent both selections from changing for the playback's lifetime (restoring their prior enabled states on cleanup), or cancel playback before displaying another frame when either selection changes. Account for selection changes serviced by the initial `drawnow` as well. Add a mid-playback run-change and checkpoint-change probe; assert selection is refused or old playback stops before further frames.

## Cleared

- **Finding 1 - PASS.** `td3Playground.m:40` retains the actual shared termination reason. `td3WaypointsVerdict.m:8` distinguishes success, timeout, joint-limit and self-collision. The supplied check drives a genuine timeout and joint-limit transition through shared `taskStep`, and checks text for all four reasons. The function-handle seam is confined to direct playground calls; the GUI adapter still obtains the controller from a selected saved run/checkpoint.
- **Finding 2, point edits and playback lifetime - PASS for those parts.** `place`, `editPoint` and `setPoints` reject changes while `playing`; table edits restore the prior displayed values. Undo and Clear both use the guarded setter. Rendering does not rebuild the arm during playback. Frames use the local `play` result, the trail's validity controls the loop, window closure is checked before writing the outcome, and cleanup restores the Run button. These changes address the original point-edit invalidation crash. The selection issue above remains.
- **Style check adjustment - acceptable.** Compare candidates are restricted to runs with `policy.mat`; the assertions requiring settings differences and test metrics remain. This avoids choosing a currently training run without weakening those assertions.

## Evidence and scope

`checks-12.log` records checkcode zero messages and PASS for filter/frozen-options/Waypoints/style/run-5/app/GUI/replay checks. The mid-playback probe at `td3_waypoints_selfcheck.m:46` attempts a point placement, a table edit and a render. It does not change the selected run or checkpoint, so its PASS does not cover the remaining finding. These are author-run results, inspected rather than rerun.

The range changes Waypoints code/checks, the style-check fixture selection, review text and TD3 evidence logs. It does not change shared config, environment, reward or safety code, SAC, IK, the README ownership table, the run-6 launcher/preset, or PNG files. No project sources were edited by this review. Saved at the requested staging path; no push or execution approval is granted.
