% TD3 run 5 launch (docs/td3/TUNING.md section 10). Run 5 = run 4 (output/td3-dev-20261212-165606-802)
% plus one TD3-only change: a soft joint-limit barrier in the training reward (td3LimitBarrier, variant
% field limitBarrier = [k m]). Run 4 was stopped at ~30k steps: from 20k on every episode ended at a joint
% limit, and every sampled failure folded joint 4 or 5 into its stop after reaching within ~2 cm.
%   Check only (the default):  matlab -batch "run('<repo>/scripts/td3/td3_run5_launch.m')"
%   Launch:                    matlab -batch "dryRun = false; run('<repo>/scripts/td3/td3_run5_launch.m')"
if ~exist("dryRun","var"), dryRun = true; end
W = "D:/University/Selected Topics in Robotics and AI MCT464/Reinforcement Learning Project/panda-waypoint-rl";
cd(W); startup
cfg = projectConfig; model = pandaModel(cfg);
run4 = "td3-dev-20261212-165606-802";
src = td3Revalidate(load(fullfile(W,"output",run4,"spec.mat")).spec);
variant = src.variant;
variant.limitBarrier = [0.5 0.3];   % 0.5 per joint per step at the stop, 0 beyond 0.3 rad inside it
spec = td3RunSpec("dev",name="p5-td3-300k-v3-barrier",budget=src.budget, ...
    checkpointEvery=src.checkpointEvery,traceEvery=src.traceEvery,monitor=src.monitor, ...
    overrides=src.overrides,rewardOverrides=src.rewardOverrides,variant=variant, ...
    approvalNote="Ahmed, 12 Dec 2026 ~17:30, 'fix it' on run 4's joint-limit endings, via Helios; " + ...
    "run 5 = run 4 + TD3-only joint-limit barrier [0.5 0.3], TUNING.md section 10");

%% Everything except the name, the note and the new variant field must equal run 4's spec
a = rmfield(spec,["name","approvalNote","variant"]); b = rmfield(src,["name","approvalNote","variant"]);
assert(isequal(a,b),"td3:run5","Run 5 differs from run 4 in more than the barrier")
assert(isequal(rmfield(spec.variant,"limitBarrier"),src.variant),"td3:run5","Variant differs from run 4 beyond the barrier")
assert(spec.resumeFrom=="" && spec.budget==300000 && ~spec.monitor)
assert(~any(ismember([cfg.tuningSeed cfg.evaluationSeed],[cfg.trainSeeds cfg.agentSeed])),"td3:run5", ...
    "Training must not use seed 201 or 301")
[v,variantText] = td3Variant(spec.variant);
fprintf("RUN 5 SPEC = run 4 (%s) + variant: %s\n",run4,variantText)

%% The barrier: zero at the start centre, k at a stop, and zero on every stage-1 pool start pose
km = v.limitBarrier;
assert(td3LimitBarrier(cfg.startCenter,model,km)==0,"td3:run5","Barrier is not zero at the start centre")
q = cfg.startCenter; q(4) = model.lower(4);
assert(abs(td3LimitBarrier(q,model,km)-km(1))<1e-12,"td3:run5","Barrier at joint 4's stop is not k")
q(4) = model.lower(4)+km(2)/2;
assert(abs(td3LimitBarrier(q,model,km)-km(1)/4)<1e-12,"td3:run5","Barrier at half margin is not k/4")
assert(td3LimitBarrier(cfg.startCenter,model,[0 0.3])==0,"td3:run5","Barrier off is not zero")
pool = td3Cases(model,cfg,cfg.trainSeeds(1),v.stage1Pool,2);
b0 = arrayfun(@(c) td3LimitBarrier(c.q0,model,km),pool);
bw = arrayfun(@(c) max(arrayfun(@(k) td3LimitBarrier(c.witness(:,k),model,km),2:4)),pool);
fprintf("Barrier on the %d pool start poses: max %.3g (%d nonzero); on short-episode witness starts: max %.3g (%d nonzero)\n", ...
    numel(pool),max(b0),nnz(b0),max(bw),nnz(bw))
fprintf("Distance to the nearer stop at the start centre (rad): %s\n", ...
    mat2str(min(cfg.startCenter-model.lower(:),model.upper(:)-cfg.startCenter).',3))

checks = td3_preflight(spec); disp(checks)
assert(all(checks.Status~="fail"),"td3:run5","Preflight failed")
if dryRun
    disp("DRY RUN: not launched")
else
    runDir = td3_launch(spec); fprintf("LAUNCHED %s\n",runDir);
end
