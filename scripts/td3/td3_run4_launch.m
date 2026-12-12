% TD3 run 4 launch: the exact file to run (pre-registered in docs/td3/TUNING.md section 9).
% Run 4 = run 3 (output/td3-dev-20261212-100303-651) plus five TD3-only changes, tested as one bundle
% (spec.variant, td3Variant): a stage-1 case pool, actions in -1..+1 (x 0.01 rad) with the noise
% overrides x 100 so the noise in rad is unchanged, a fixed input scale, 20% one-waypoint and 20%
% two-waypoint training episodes, and the time-remaining input clamped at >= 0.75.
%   Check only (the default):  matlab -batch "run('<repo>/scripts/td3/td3_run4_launch.m')"
%   Launch:                    matlab -batch "dryRun = false; run('<repo>/scripts/td3/td3_run4_launch.m')"
% Launch only after Nyx's GO and Helios's push; this file does not decide it.
if ~exist("dryRun","var"), dryRun = true; end
W = "D:/University/Selected Topics in Robotics and AI MCT464/Reinforcement Learning Project/panda-waypoint-rl";
cd(W); startup
cfg = projectConfig; model = pandaModel(cfg);
run3 = "td3-dev-20261212-100303-651";
src = td3Revalidate(load(fullfile(W,"output",run3,"spec.mat")).spec);
variant = struct("inputScale",true,"actionScale",true,"stage1Pool",1000,"shortEpisodes",[0.2 0.2],"timeFloor",0.75);
% Noise in agent units (1 unit = 0.01 rad): x 100 of run 3's rad values. The decay rate has no unit.
o = src.overrides;
o.ExplorationStd = 0.3; o.ExplorationStdMin = 0.1;
o.TargetSmoothStd = 0.2; o.TargetSmoothStdMin = 0.2; o.TargetSmoothLimit = 0.5;
spec = td3RunSpec("dev",name="p4-td3-300k-v3-bundle5",budget=src.budget, ...
    checkpointEvery=src.checkpointEvery,traceEvery=src.traceEvery,monitor=src.monitor, ...
    overrides=o,rewardOverrides=src.rewardOverrides,variant=variant, ...
    approvalNote="Ahmed approved the section 8 recommendation (15:12, 'Yes, prep run 4') and widened it " + ...
    "(15:30, 'yes put all five in run 4 if theyre good to do'), 12 Dec 2026, via Helios; run 4 = run 3 + " + ...
    "five TD3-only changes tested as one bundle, pre-registered in TUNING.md section 9");

%% Everything except the name, the note, the variant and the noise units must equal run 3's spec
noise = ["ExplorationStd","ExplorationStdMin","TargetSmoothStd","TargetSmoothStdMin","TargetSmoothLimit"];
a = rmfield(spec,["name","approvalNote","variant"]); b = rmfield(src,["name","approvalNote","variant"]);
a.overrides = rmfield(a.overrides,noise); b.overrides = rmfield(b.overrides,noise);
assert(isequal(a,b),"td3:run4","Run 4 differs from run 3 in more than the variant and the noise units")
assert(isempty(fieldnames(src.variant)),"td3:run4","Run 3 had no variant")
unit = cfg.maxIncrement(1);
assert(all(cfg.maxIncrement==unit) && unit==0.01,"td3:run4","Expected 0.01 rad on every joint")
for k = noise   % the same noise in rad as run 3
    assert(abs(unit*spec.overrides.(k)-src.overrides.(k))<=1e-15,"td3:run4","%s in rad differs from run 3",k)
end
assert(spec.overrides.ExplorationStdDecay==src.overrides.ExplorationStdDecay)
assert(spec.resumeFrom=="" && spec.budget==300000 && spec.checkpointEvery==10000 && spec.traceEvery==20 && ~spec.monitor)
assert(~any(ismember([cfg.tuningSeed cfg.evaluationSeed],[cfg.trainSeeds cfg.agentSeed])),"td3:run4", ...
    "Training must not use seed 201 or 301")
[v,variantText] = td3Variant(spec.variant);
fprintf("RUN 4 SPEC = run 3 (%s) + variant: %s\n",run3,variantText); disp(spec); disp(spec.overrides); disp(spec.rewardOverrides)
fprintf("Noise in rad (= run 3): ")
for k = noise, fprintf("%s %.4g  ",k,unit*spec.overrides.(k)); end
fprintf("\n")

%% The fixed input scale (td3ObservationScale)
[scale,names,why] = td3ObservationScale(model,cfg);
disp(table(names,scale,why,VariableNames=["Input","Scale","Reason"]))

%% The stage-1 pool: seed 31 only, built and cached now so the worker starts at once
t = tic;
pool = td3Cases(model,cfg,cfg.trainSeeds(1),v.stage1Pool,2);
ids = string({pool.id});
one = td3Cases(model,cfg,cfg.trainSeeds(1),1,1);
assert(numel(unique(ids))==v.stage1Pool && all(startsWith(ids,cfg.trainSeeds(1)+"-")),"td3:run4","Bad stage-1 pool")
assert(isequal(pool(1).targets,one.targets) && isequal(pool(1).q0,one.q0),"td3:run4","Pool case 1 is not 31-001")
fprintf("Stage-1 pool: %d distinct seed-%d cases (%s ... %s), case 1 = run 3's 31-001, %.0f s\n", ...
    numel(pool),cfg.trainSeeds(1),ids(1),ids(end),toc(t))
d = vecnorm(diff(cat(3,pool.targets),1,2));   % segment lengths, m
fprintf("Pool target-to-target segment lengths %.3f-%.3f m (stage-1 range %.3f-%.3f m)\n",min(d,[],"all"),max(d,[],"all"),cfg.segmentRange(1,:))

%% Short episodes start from the case's own witness pose
for k = [3 4]
    [~,s0] = taskReset(model,pool(1),cfg);
    [obs,s] = td3StartAt(s0,pool(1),k,model,cfg);
    fprintf("Start at waypoint %d: active %d, error %.3f m, Waypoints counter %d, time input %.2f\n", ...
        k,s.active,s.error,s.completed,obs(13))
end

%% The run 4 agent (seed 401): obsScale layer in the actor and both critics, noise as above
env = rlFunctionEnv(rlNumericSpec([20 1]),rlNumericSpec([7 1],LowerLimit=-1,UpperLimit=1), ...
    @(~,s) deal(zeros(20,1),0,true,s),@() deal(zeros(20,1),0));
prior = rng; rng(cfg.agentSeed,"twister"); agent = td3MakeAgent(env,cfg,v,model); rng(prior)
td3ApplyOverrides(agent,spec.overrides);
c = getCritic(agent);
nets = {getModel(getActor(agent)),getModel(c(1)),getModel(c(2))};
assert(all(cellfun(@(n) any(string({n.Layers.Name})=="obsScale"),nets)),"td3:run4","obsScale layer missing")
x = agent.AgentOptions.ExplorationModel; tp = agent.AgentOptions.TargetPolicySmoothModel;
fprintf("Agent: obsScale in actor and both critics; exploration std %.3g (%.3g rad), smoothing std %.3g limit %.3g (%.3g, %.3g rad)\n", ...
    x.StandardDeviation,unit*x.StandardDeviation,tp.StandardDeviation,tp.UpperLimit,unit*tp.StandardDeviation,unit*tp.UpperLimit)

checks = td3_preflight(spec); disp(checks)
assert(all(checks.Status~="fail"),"td3:run4","Preflight failed")
if dryRun
    disp("DRY RUN: not launched")
else
    runDir = td3_launch(spec); fprintf("LAUNCHED %s\n",runDir);
end
