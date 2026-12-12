% TD3 run 3 launch: the exact file to run (pre-registered in docs/td3/TUNING.md section 7).
% One change from run 2 (output/td3-dev-20261212-043248-131): actor L2 regularisation 1e-4 -> 0.
%   Launch:   matlab -batch "run('<repo>/scripts/td3/td3_run3_launch.m')"
%   Check only, no launch:   matlab -batch "dryRun = true; run('<repo>/scripts/td3/td3_run3_launch.m')"
% The launch decision is Helios's under Ahmed's 10:00 rule; this file does not decide it.
if ~exist("dryRun","var"), dryRun = false; end
W = "D:/University/Selected Topics in Robotics and AI MCT464/Reinforcement Learning Project/panda-waypoint-rl";
cd(W); startup
run2 = "td3-dev-20261212-043248-131";
src = load(fullfile(W,"output",run2,"spec.mat")).spec;
o = src.overrides; o.ActorL2Regularization = 0;
spec = td3RunSpec("dev",name="p3-td3-300k-v2-lr3e-4-actorl2-0",budget=src.budget, ...
    checkpointEvery=src.checkpointEvery,traceEvery=src.traceEvery,monitor=src.monitor, ...
    overrides=o,rewardOverrides=src.rewardOverrides, ...
    approvalNote="Ahmed: if not back by 10:00, run another trial while Claude weekly < 50% (12 Dec 2026, via Helios); " + ...
    "run 3 = one TD3-only change from run 2: actor L2 regularisation 1e-4 -> 0, pre-registered in TUNING.md section 7");

% Everything except the name, the note and the one override must equal run 2's spec.
a = rmfield(spec,["name","approvalNote"]); b = rmfield(td3Revalidate(src),["name","approvalNote"]);   % run 2 predates spec.variant
a.overrides = rmfield(a.overrides,"ActorL2Regularization");
assert(isequal(a,b),"td3:run3","Run 3 differs from run 2 in more than the actor L2 override")
assert(~isfield(src.overrides,"ActorL2Regularization") && spec.overrides.ActorL2Regularization==0)
assert(spec.resumeFrom=="" && spec.budget==300000 && spec.checkpointEvery==10000 && spec.traceEvery==20 && ~spec.monitor)
fprintf("RUN 3 SPEC = run 2 (%s) + ActorL2Regularization 0\n",run2); disp(spec); disp(spec.overrides); disp(spec.rewardOverrides)
checks = td3_preflight(spec); disp(checks)
if dryRun
    disp("DRY RUN: not launched")
else
    runDir = td3_launch(spec); fprintf("LAUNCHED %s\n",runDir);
end
