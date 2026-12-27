function scores = score_policies(runDir,kind,files)
% Score saved policies on development routes. Neither tuning nor final routes are used.
% pilot: 40 one-target starts from a separate seed. selection: 50 full routes, seed 101.
arguments
    runDir (1,1) string
    kind (1,1) string {mustBeMember(kind,["pilot","two-target","selection"])}
    files string = strings(0,1)
end

%% 1. Choose policies and routes
cfg = projectConfig;
model = pandaModel(cfg);
listing = dir(fullfile(runDir,"policies","policy-*.mat"));
if isempty(files)
    files = string({listing.name}).';
    if kind=="selection"
        files = files(double(extract(files,digitsPattern(6)))>=cfg.selectionFrom);
    end
end
if kind=="selection"
    cases = sampleCases(model,cfg,cfg.validationSeed,50,3);
    starts = [(1:50).',ones(50,1),zeros(50,1)];
else
    stage = 1+(kind=="two-target");
    [cases,starts] = curriculumBank(model,cfg,cfg.pilotSeed+100*stage,stage,40);
    starts(1:40,1) = 1:40;
end

%% 2. Roll out each policy without exploration
rows = cell(numel(files),1);
for j = 1:numel(files)
    saved = load(fullfile(runDir,"policies",files(j)),"policy","globalStep");
    controller = frozenController(saved.policy,cfg);
    trials = cell(numel(cases),1);
    for k = 1:numel(cases)
        trials{k} = rolloutCase(controller,model,cfg,cases(starts(k,1)),starts(k,2),starts(k,3));
    end
    t = vertcat(trials{:});
    writetable(t,fullfile(runDir,kind+"-"+erase(files(j),".mat")+".csv"))
    rows{j} = table(files(j),saved.globalStep,height(t),sum(t.Success),sum(t.JointLimit+t.Collision), ...
        sum(t.Waypoints),mean(t.FinalErrorM),mean(t.SquaredActionChangeRad2),mean(t.SimulatedSeconds), ...
        VariableNames=["Policy","GlobalStep","Trials","Success","Violations","Holds","FinalErrorM", ...
        "SquaredActionChange","SimulatedSeconds"]);
    disp(rows{j})
end
scores = sortrows(vertcat(rows{:}),["Success","Violations","Holds","FinalErrorM","GlobalStep"], ...
    ["descend","ascend","descend","ascend","ascend"]);
writetable(scores,fullfile(runDir,kind+"-scores.csv"))
end
