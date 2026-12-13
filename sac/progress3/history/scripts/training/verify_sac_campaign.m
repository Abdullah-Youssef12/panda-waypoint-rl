function verify_sac_campaign(folder)
% Replay the selected frozen checkpoint and check all waypoint events.
status = jsondecode(fileread(fullfile(folder,"metadata.json")));
assert(~any(string(status.outcome)==["running","preflight_passed"]) && ~status.assessmentSeedOpened)
assert(status.previousConfirmedSteps+status.previousInterruptedUpperBound+status.campaignSteps<=status.approvedTotal)
replayCheckpoint(folder,string(status.checkpoint),"selected-checkpoint-replay.csv")
files = dir(fullfile(folder,"*","score.csv"));
scores = cell(numel(files),1);
for k = 1:numel(files)
    scores{k} = readtable(fullfile(files(k).folder,files(k).name),TextType="string");
    episodes = readtable(fullfile(files(k).folder,"episodes.csv"));
    scores{k}.MeanWaypoints = mean(episodes.Waypoints);
end
scores = vertcat(scores{:});
criteria = [-scores.Stage,scores.Violations,-scores.FullRoutes,-scores.MeanWaypoints,-scores.Reached, ...
    -scores.MeanLongestHold,scores.MeanClosestErrorM];
[~,order] = sortrows(criteria);
best = scores(order(1),:);
writetable(best,fullfile(folder,"best-observed-checkpoint.csv"));
if best.Checkpoint~=string(status.checkpoint)
    replayCheckpoint(folder,best.Checkpoint,"best-observed-checkpoint-replay.csv");
end
end

function replayCheckpoint(folder,checkpointPath,filename)
checkpoint = load(checkpointPath,"agent","metadata");
stage = checkpoint.metadata.score.Stage;
cfg = checkpoint.metadata.configuration;
model = pandaModel(cfg);
if stage==1
    gate = load(fullfile(folder,"protocol.mat"),"gate1");
    cases = gate.gate1;
else
    gate = load(fullfile(folder,compose("stage-%d-cases.mat",stage)),"gate");
    cases = gate.gate;
end
policy = frozenController(checkpoint.agent,checkpoint.metadata.actionScale);
path = fileparts(checkpointPath);
expected = readtable(fullfile(path,"episodes.csv"),TextType="string");
results = cell(numel(cases),1);
for k = 1:numel(cases)
    [row,trace] = rolloutCase(policy,model,cfg,cases(k));
    saved = readtable(fullfile(path,"trace-"+cases(k).id+".csv"));
    assert(isequal(size(saved),size(trace)))
    sameEvents = ["Step","ActiveWaypoint","Done","Dwell","HoldEvent","WaypointEvent", ...
        "SuccessEvent","TimeoutEvent","Completed"];
    discreteMatch = isequal(trace{:,sameEvents},saved{:,sameEvents});
    gap = max(abs(table2array(trace)-table2array(saved)),[],"all");
    tcpErrorGap = max(abs(trace.ErrorM-saved.ErrorM));
    actionColumns = compose("Increment%d",1:7);
    actionGap = max(abs(trace{:,actionColumns}-saved{:,actionColumns}),[],"all");
    assert(discreteMatch && row.Termination==expected.Termination(k) && row.Waypoints==expected.Waypoints(k) ...
        && tcpErrorGap<1e-4 && actionGap<1e-5, ...
        "Case %s changed on replay (error gap %.9g m, action gap %.9g rad).",row.CaseId,tcpErrorGap,actionGap)
    events = find(trace.WaypointEvent);
    assert(isequal(trace.ActiveWaypoint(events).',1:row.Waypoints))
    for n = 1:numel(events)
        span = events(n)-cfg.holdSteps+1:events(n);
        assert(all(trace.HoldEvent(span)==1 & trace.ActiveWaypoint(span)==n ...
            & trace.ErrorM(span)<=cfg.positionTolerance))
    end
    row.TraceMaxDifference = gap;
    row.MaxErrorDifferenceM = tcpErrorGap;
    row.MaxActionDifferenceRad = actionGap;
    results{k} = row;
end
results = vertcat(results{:});
assert(nnz(results.Success)==checkpoint.metadata.score.FullRoutes)
writetable(results,fullfile(folder,filename));
fprintf("Verified %d frozen gate replays, %d complete routes.\n",height(results),nnz(results.Success))
end
