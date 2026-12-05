function folder = progress2_checklist(cfg)
% Print and save the Progress 2 marking-checklist evidence from a fresh native run.
% Runs validate_env, then adds the reset table, a clipping example, terminal outputs,
% reward/isDone plots per sequence and a 30-case baseline with actions drawn in [-1, 1].
arguments
    cfg (1,1) struct = projectConfig
end
model = pandaModel(cfg);

%% 0. Fresh validation run (scripted sequences, safety demos, scaled random baseline)
validation = validate_env(cfg);
folder = makeRunFolder("checklist");
fprintf("\nValidation folder: %s\nChecklist folder:  %s\n",validation,folder)

%% 1. Twenty resets: joint limits, collision, start range and target box
fprintf("\n== 1. Resets (seed %d) ==\n",cfg.validationSeed)
cases = sampleCases(model,cfg,cfg.validationSeed,20,3);
rows = cell(20,1);
for k = 1:20
    c = cases(k);
    [obs,state] = taskReset(model,c,cfg);
    offset = c.q0-cfg.startCenter;
    rows{k} = table(string(c.id),all(c.q0>=model.lower & c.q0<=model.upper), ...
        min([c.q0-model.lower; model.upper-c.q0]),pandaSafety(model,c.q0)=="", ...
        all(abs(offset)<=cfg.startSpread),max(abs(offset)./cfg.startSpread), ...
        all(c.targets>=cfg.workspaceMin & c.targets<=cfg.workspaceMax,'all'), ...
        state.active==1 && state.dwell==0 && all(obs(14:20)==0), ...
        VariableNames=["CaseId","WithinJointLimits","MinLimitMarginRad","CollisionFree", ...
        "StartInRange","MaxOffsetOverSpread","TargetsInBox","CleanTaskMemory"]);
end
resets = vertcat(rows{:});
disp(resets)
assert(all(resets{:,["WithinJointLimits","CollisionFree","StartInRange","TargetsInBox","CleanTaskMemory"]},'all'))
fprintf("20/20 resets within joint limits, collision-free, start within qReady +/- spread, targets in X %.2f-%.2f, Y %.2f-%.2f, Z %.2f-%.2f m\n", ...
    [cfg.workspaceMin cfg.workspaceMax].')
writetable(resets,fullfile(folder,"reset-checks.csv"))
targets = reshape([cases.targets],3,[]).';
writetable(array2table([repelem((1:20).',4) repmat((1:4).',20,1) targets], ...
    VariableNames=["Case","Waypoint","X","Y","Z"]),fullfile(folder,"reset-targets.csv"))

%% 2. Clipping: requested values above the limit are saturated
fprintf("\n== 2. Clipping (limit %.2f rad per joint) ==\n",cfg.maxIncrement(1))
[~,state] = taskReset(model,cases(1),cfg);
q0 = state.q;
requested = [0.5; -2; 0.003; -0.004; 1; -0.02; 0.01];
[~,~,~,state] = taskStep(requested,state,model,cfg);
clip = table((1:7).',requested,state.clipped,state.q-q0,abs(state.q-q0)<=cfg.maxIncrement+1e-15, ...
    VariableNames=["Joint","RequestedRad","ClippedRad","AppliedDeltaQRad","AbsDeltaQWithinLimit"]);
disp(clip)
assert(all(clip.AbsDeltaQWithinLimit))
writetable(clip,fullfile(folder,"clipping-example.csv"))

%% 3-4. Terminal outputs of the safety sequences
fprintf("\n== 3-4. Safety terminations (rejected candidate, isDone and reward) ==\n")
disp(readtable(fullfile(validation,"failure-summary.csv")))
names = ["ordered-success","interrupted-hold","joint-limit","self-collision"];
purposes = ["Follow the witness route and hold at all four targets: expected success", ...
    "Leave the first target mid-hold: dwell must clear, then timeout at step 400", ...
    "Steady +0.01 rad on joint 1: expected joint-limit termination", ...
    "Bounded motion toward a self-colliding pose: expected self-collision termination"];
last = cell(4,1);
for k = 1:4
    t = readtable(fullfile(validation,names(k)+".csv"));
    last{k} = [table(names(k),VariableNames="Sequence") t(end,["Step","Reward","Done","Completed"])];
end
terminal = vertcat(last{:});
disp(terminal)
writetable(terminal,fullfile(folder,"terminal-steps.csv"))

%% 5-7. Reward and isDone against the step for each sequence
fprintf("\n== 5-7. Sequences and their purpose ==\n")
for k = 1:4
    fprintf("%-17s %s\n",names(k)+":",purposes(k))
    t = readtable(fullfile(validation,names(k)+".csv"));
    fig = figure(Visible="off",Color="white",Theme="light",Position=[100 100 900 460]);
    tl = tiledlayout(fig,2,1,TileSpacing="compact");
    title(tl,names(k)+": "+purposes(k),FontSize=10)
    nexttile
    plot(t.Step,t.Reward,LineWidth=1)
    ylabel("Reward"); grid on; xlim([0 cfg.maxSteps])
    nexttile
    stairs(t.Step,t.Done,LineWidth=1.2)
    ylabel("isDone"); xlabel("Step"); ylim([-0.1 1.1]); yticks([0 1]); grid on; xlim([0 cfg.maxSteps])
    exportgraphics(fig,fullfile(folder,names(k)+"-reward-isdone.png"),Resolution=200)
    close(fig)
end
writetable(table(names.',purposes.',VariableNames=["Sequence","Purpose"]),fullfile(folder,"sequences.csv"))

%% 8-9. Thirty cases with random actions drawn in [-1, 1] (clipped by the environment)
fprintf("\n== 8-9. Random actions in [-1, 1]: case seed %d, action seed %d ==\n", ...
    cfg.baselineSeed,cfg.baselineSeed+1)
stream = RandStream("mt19937ar",Seed=cfg.baselineSeed+1);
policy = @(~,~)2*rand(stream,7,1)-1;
baseline = sampleCases(model,cfg,cfg.baselineSeed,30,3);
rows = cell(30,1);
maxDelta = 0;
for k = 1:30
    [rows{k},trace] = rolloutCase(policy,model,cfg,baseline(k));
    maxDelta = max(maxDelta,max(abs(trace{:,compose("Increment%d",1:7)}),[],"all"));
end
episodes = vertcat(rows{:});
writetable(episodes,fullfile(folder,"random-unit-episodes.csv"))
summary = table(cfg.baselineSeed,cfg.baselineSeed+1,sum(episodes.Success),100*mean(episodes.Success), ...
    mean(episodes.Return),std(episodes.Return),sum(episodes.JointLimit),sum(episodes.Collision), ...
    sum(episodes.Termination=="timeout"),maxDelta,VariableNames=["CaseSeed","ActionSeed", ...
    "Successes","SuccessPercent","MeanReturn","SDReturn","JointLimit","Collision","Timeout","MaxAbsDeltaQRad"]);
disp(summary)
writetable(summary,fullfile(folder,"random-unit-summary.csv"))
scaled = readtable(fullfile(validation,"summary.csv"));
fprintf("Scaled baseline in validation run (actions 0.01*[-1,1]): return %.3f +/- %.3f\n", ...
    scaled.Mean(scaled.Metric=="Return"),scaled.SD(scaled.Metric=="Return"))
writeRunMetadata(folder,struct("configuration",cfg,"matlab",version,"computer",computer, ...
    "validationFolder",validation));
fprintf("\nChecklist evidence saved in %s\n",folder)
end
