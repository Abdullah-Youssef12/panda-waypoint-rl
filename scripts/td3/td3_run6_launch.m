% TD3 run 6 = run 5 (output/td3-dev-20261212-172907-282, the 10/10 and 1000/1000 policy line) plus three
% TD3-only changes Ahmed asked for on 13 Dec ("fixed noisy motion and make it smoother", "faster",
% "work on more than 4 waypoints ... have run 6 prep for that"):
%   1. Smoother motion: variant.actionFilter = 0.3. Each applied increment is 0.3 x the policy's request
%      + 0.7 x the previous applied increment, in training and evaluation, BEFORE the shared clip and
%      safety check. Step-to-step jitter is cut to about a fifth (gain 0.3/1.7 at the fastest flip);
%      the lag is about 2 steps (0.1 s). The agent already sees the previous increment (obs 14:20).
%   2. Faster training: learn every 100 environment steps with 60 mini-batches (0.6 updates per step).
%      Run 5 learned at each episode end with 100 mini-batches, which became 1.3-1.4 updates per step
%      once episodes got short, and learning was ~95% of the wall time (SPEED.md section 4).
%   3. More waypoints: variant.hideIndex = true. The waypoint-number input always reads 1, so the policy
%      learns "reach the current point" with no "point 3 of 4" habit, and the Waypoints tab can chain
%      up to 12 points in groups of four. Reward, task and cases are unchanged.
% Fresh run: a variant change cannot continue a checkpoint (td3Continuation refuses it).
%   Check only and stage the app preset (default):  matlab -batch "run('<repo>/scripts/td3/td3_run6_launch.m')"
%   Launch:                                       matlab -batch "dryRun = false; run('<repo>/scripts/td3/td3_run6_launch.m')"
% The app's Configure tab offers the staged preset "Run 6: smoother, faster, any number of waypoints" and launches it with Start.
if ~exist("dryRun","var"), dryRun = true; end
W = "D:/University/Selected Topics in Robotics and AI MCT464/Reinforcement Learning Project/panda-waypoint-rl";
cd(W); startup
cfg = projectConfig;
run5 = "td3-dev-20261212-172907-282";
src = td3Revalidate(load(fullfile(W,"output",run5,"spec.mat")).spec);
variant = src.variant; variant.actionFilter = 0.3; variant.hideIndex = true;
overrides = src.overrides; overrides.LearningFrequency = 100; overrides.MaxMiniBatchPerEpoch = 60;
spec = td3RunSpec("dev",name="p6-td3-300k-smooth-fast",budget=src.budget, ...
    checkpointEvery=src.checkpointEvery,traceEvery=src.traceEvery,monitor=src.monitor, ...
    overrides=overrides,rewardOverrides=src.rewardOverrides,variant=variant, ...
    approvalNote="Ahmed, 13 Dec 2026 evening, 'a run with fixed noisy motion and make it smoother', " + ...
    "'prep the new run to be smoother and faster', 'more than 4 waypoints', via Helios; " + ...
    "run 6 = run 5 + action filter 0.3 + waypoint number hidden + learn every 100 steps x 60");

%% Everything except the name, the note and the three changes must equal run 5's spec
a = rmfield(spec,["name","approvalNote","variant","overrides"]); b = rmfield(src,["name","approvalNote","variant","overrides"]);
assert(isequal(a,b),"td3:run6","Run 6 differs from run 5 in more than the three changes")
assert(isequal(rmfield(td3Variant(spec.variant),["actionFilter","hideIndex"]),rmfield(td3Variant(src.variant),["actionFilter","hideIndex"])),"td3:run6","Variant differs beyond the filter and hidden index")
assert(isequal(rmfield(spec.overrides,["LearningFrequency","MaxMiniBatchPerEpoch"]),src.overrides),"td3:run6","Overrides differ beyond learning cost")
assert(spec.resumeFrom=="" && spec.budget==300000 && ~spec.monitor)
assert(~any(ismember([cfg.tuningSeed cfg.evaluationSeed],[cfg.trainSeeds cfg.agentSeed])),"td3:run6", ...
    "Training must not use seed 201 or 301")
[~,variantText] = td3Variant(spec.variant);
fprintf("RUN 6 SPEC = run 5 (%s) + variant: %s; LearningFrequency 100, MaxMiniBatchPerEpoch 60\n",run5,variantText)

checks = td3_preflight(spec); disp(checks)
assert(all(checks.Status~="fail"),"td3:run6","Preflight failed")
staged = fullfile(W,"scripts","td3","presets",spec.name+".json");
if ~isfolder(fileparts(staged)), mkdir(fileparts(staged)); end
writelines(jsonencode(spec,PrettyPrint=true),staged); fprintf("STAGED app preset %s\n",staged)
if dryRun
    disp("DRY RUN: not launched")
else
    runDir = td3_launch(spec); fprintf("LAUNCHED %s\n",runDir);
end
