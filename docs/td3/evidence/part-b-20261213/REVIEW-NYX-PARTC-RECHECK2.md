# Nyx - TD3 Part C second recheck, 13 December 2026

**PASS. Both original P2 findings and the selector-change follow-up are cleared. No new blocking finding in the reviewed changes.**

Reviewed `47dbb4c..335c07f`, focusing on `5c927ab..335c07f`, on `td3-workstation`. Verified HEAD `335c07f3cb8a6da5c406228172f8056f342dc7db` and a clean tracked working tree. Read the exact follow-up diff, current owning code, combined file inventory, and supplied `checks-13.log`. This was a static recheck; no MATLAB, simulation, evaluation or training was run, and run 6 was not accessed or changed.

## Findings cleared

1. **Safety termination reported as timeout - PASS.** `scripts/td3/gui/td3Playground.m:40` preserves the shared task's termination reason. `td3WaypointsVerdict.m:8` gives distinct success, timeout, joint-limit and self-collision messages. The prior fix remains intact. The checks exercise actual timeout and joint-limit transitions and all four verdict messages. The controller-handle seam does not change the GUI's saved-agent loading path.

2. **Point edits invalidating playback - PASS.** The playing guards on placement, table editing and the shared point setter remain intact; Undo and Clear go through that setter. Playback uses its local result. Render avoids rebuilding the arm during playback, and cleanup restores the Run button on normal completion, cancellation or error. The supplied timer probe attempts edits while playback is processing callbacks and asserts that the point list is unchanged.

3. **Run/checkpoint selection changing during playback - PASS.** `td3WaypointsTab.m:118` reads both selectors before each moving frame. A change clears the stored result, shows the explicit stopped message and returns before the next `show`/trail update at line 125. This also catches a selection change serviced by the initial `drawnow` before any moving playback frame is displayed. The cleanup executes on this return. `td3_waypoints_selfcheck.m:43` now changes each selector during playback and requires both an empty result and the stopped message. The guard checks values directly, so the programmatic dropdown probes exercise the same cancellation condition as a user selection.

## Evidence and scope

`checks-13.log` records checkcode zero messages and PASS for the action-filter, frozen-options, Waypoints (including selector probes), style, run-5, app-redesign, GUI and saved-replay checks. These are supplied native MATLAB results, inspected rather than independently rerun. The Compare fixture filter retains the assertions for real settings differences and test metrics.

The combined range changes Waypoints implementation/checks, the style-check candidate filter, review records and TD3 evidence logs. No shared configuration, environment, SAC, IK, shared reward/safety code, README ownership table, PNG, or run-6 launcher/preset changes are present. Only this requested review file was written. This PASS is a review verdict, not acceptance or push/execution approval.
