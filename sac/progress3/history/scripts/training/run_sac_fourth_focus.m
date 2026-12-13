function folder = run_sac_fourth_focus
% Continue the best frozen SAC policy with interleaved training-only starts.
campaign = fullfile("output","sac-campaign-20261212-010243-973");
prior = jsondecode(fileread(fullfile(campaign,"metadata.json")));
assert(prior.availableSteps==15000 && ~prior.assessmentSeedOpened)
confirmation = readtable(fullfile(campaign,"best-observed-checkpoint.csv"),TextType="string");
source = load(confirmation.Checkpoint,"agent","metadata");
cfg = source.metadata.configuration;
assert(cfg.curriculumWaypoints==4 && cfg.holdSteps==10 && cfg.positionTolerance==0.02)
assert(cfg.budget==prior.approvedTotal)
model = pandaModel(cfg);
cases = load(fullfile(campaign,"stage-3-cases.mat"),"bank","gate");
assert(~any(startsWith(string({cases.bank.id}),"301-")) ...
    && ~any(startsWith(string({cases.gate.id}),"301-")))
assert(isempty(intersect(string({cases.bank.id}),string({cases.gate.id}))))
previousFocus = dir(fullfile("output","sac-fourth-focus-*"));
assert(~any([previousFocus.isdir]), ...
    "Reconcile the previous fourth-waypoint run before starting another.")
folder = makeRunFolder("sac-fourth-focus");
fprintf("Evidence directory: %s\n",folder)
used = 0;
budget = 5000;
best = confirmation.Checkpoint;
bestRows = table;
update("preflight",0)
checks = checkTransactions(model,cfg,cases.bank(1));
assert(all(checks.Status=="PASS"))
writetable(checks,fullfile(folder,"environment-checks.csv"))
targeted = arrayfun(@targetedReset,cases.bank);
save(fullfile(folder,"protocol.mat"),"cases","targeted","cfg")
baselinePath = fullfile(folder,"baseline");
baseline = replay(source.agent,baselinePath);
original = readtable(fullfile(campaign,"best-observed-checkpoint-replay.csv"),TextType="string");
assert(isequal(baseline.CaseId,original.CaseId) && isequal(baseline.Waypoints,original.Waypoints) ...
    && isequal(baseline.Termination,original.Termination) && ~any(baseline.JointLimit|baseline.Collision) ...
    && max(abs(baseline.FinalErrorM-original.FinalErrorM))<1e-4)
fprintf("Baseline: %d/12 full, %d/12 first three, %d/12 entered waypoint four, best hold %d.\n", ...
    nnz(baseline.Success),nnz(baseline.Waypoints>=3),nnz(baseline.EnteredFourth),max(baseline.FourthHold))
bestRows = baseline;
reference = baseline;
seed = source.metadata.trainingSeed+33000;
candidate = struct("agent",source.agent,"replay","uniform-her","randomState",source.metadata.randomState, ...
    "resetCursor",0,"relabeledByDirection",zeros(1,4));
for block = 1:prior.availableSteps/budget
    assert(used+budget<=prior.availableSteps)
    path = fullfile(folder,compose("block-%02d",block));
    mkdir(path)
    writeRunMetadata(path,struct("budget",budget,"confirmedBeforeBlock",used,"resetSeed",seed, ...
        "sourceCheckpoint",best,"fullAndTargetedEpisodes","alternate, starting with full"),"request.json")
    update("training",budget)
    [candidate,actual] = sacCampaignBlock(candidate,cfg,model,cases.bank,seed,budget,path,targeted);
    used = used+actual;
    update("verifying",0)
    agent = candidate.agent;
    metadata = source.metadata;
    metadata = rmfield(metadata,"score");
    metadata.mode = "fourth-waypoint-focus";
    metadata.initialCheckpoint = confirmation.Checkpoint;
    metadata.focusSteps = used;
    metadata.resetSeed = seed;
    metadata.resetCursor = candidate.resetCursor;
    metadata.randomState = candidate.randomState;
    checkpoint = fullfile(path,"policy.mat");
    save(checkpoint,"agent","metadata","-v7.3")
    frozen = load(checkpoint,"agent");
    result = replay(frozen.agent,path);
    safe = ~any(result.JointLimit|result.Collision);
    retained = nnz(result.Waypoints>=3)>=nnz(baseline.Waypoints>=3) ...
        && sum(min(result.Waypoints,3))>=sum(min(baseline.Waypoints,3));
    improve = nnz(result.Success)>nnz(reference.Success) || ...
        (nnz(result.Success)==nnz(reference.Success) ...
        && nnz(result.EnteredFourth)>=nnz(reference.EnteredFourth) ...
        && sum(result.FourthHold)>sum(reference.FourthHold));
    training = readtable(fullfile(path,"training-episodes.csv"));
    assert(sum(training.Steps)==actual && any(training.InitialWaypoint==1) && any(training.InitialWaypoint==4))
    resultSummary = table(actual,used,nnz(result.Success),nnz(result.Waypoints>=3), ...
        nnz(result.EnteredFourth),max(result.FourthHold),sum(result.FourthHold), ...
        nnz(result.JointLimit),nnz(result.Collision),safe,retained,improve, ...
        sum(training.Steps(training.InitialWaypoint==1)),sum(training.Steps(training.InitialWaypoint==4)), ...
        VariableNames=["BlockSteps","FocusSteps","FullRoutes","FirstThree","EnteredFourth","MaxFourthHold", ...
        "SumFourthHolds","JointLimits","Collisions","Safe","Retained","Improved","FullTrainingSteps","TargetedTrainingSteps"]);
    writetable(resultSummary,fullfile(path,"summary.csv"));
    disp(resultSummary)
    if ~(safe && retained && improve)
        update("stopped_at_development_check",0)
        return
    end
    best = checkpoint;
    bestRows = result;
    reference = result;
    update("passed_continuation_check",0)
end
update("budget_complete",0)

    function state = targetedReset(caseData)
        % Choose an outside-tolerance point on a validated fourth-leg witness.
        [~,state] = taskReset(model,caseData,cfg);
        from = caseData.witness(:,4);
        to = caseData.witness(:,5);
        leg = ceil(max(abs(to-from)./cfg.maxIncrement));
        steps = ceil(max(abs(diff(caseData.witness,1,2))./cfg.maxIncrement,[],1));
        desiredError = 0.045;
        for interval = 0:leg
            start = from+(to-from)*interval/leg;
            position = pandaPose(model,start);
            errorM = norm(position-caseData.targets(:,4));
            if errorM <= desiredError && errorM > cfg.positionTolerance ...
                    && all(position>=cfg.workspaceMin & position<=cfg.workspaceMax) ...
                    && pandaSafety(model,start)==""
                state.q = start;
                state.position = position;
                state.candidate = start;
                state.active = 4;
                state.completed = 3;
                state.steps = sum(steps(1:3))+3*cfg.holdSteps+interval;
                state.error = errorM;
                state.caseId = caseData.id+"-fourth";
                assert(state.steps+leg-interval+cfg.holdSteps<=cfg.maxSteps)
                return
            end
        end
        error("No valid approach reset for %s",caseData.id)
    end

    function results = replay(agent,path)
        if ~isfolder(path)
            mkdir(path)
        end
        policy = frozenController(agent,cfg.maxIncrement);
        rows = cell(numel(cases.gate),1);
        for k = 1:numel(cases.gate)
            [row,trace] = rolloutCase(policy,model,cfg,cases.gate(k));
            events = find(trace.WaypointEvent);
            assert(isequal(trace.ActiveWaypoint(events).',1:row.Waypoints))
            for n = 1:numel(events)
                span = events(n)-cfg.holdSteps+1:events(n);
                assert(all(trace.HoldEvent(span)==1 & trace.ActiveWaypoint(span)==n ...
                    & trace.ErrorM(span)<=cfg.positionTolerance))
            end
            fourth = trace.ActiveWaypoint==4;
            row.EnteredFourth = any(fourth & trace.ErrorM<=cfg.positionTolerance);
            row.ClosestFourthErrorM = NaN;
            if any(fourth)
                row.ClosestFourthErrorM = min(trace.ErrorM(fourth));
            end
            intervals = find(fourth & trace.HoldEvent==1);
            edges = [0;find(diff(intervals)>1);numel(intervals)];
            row.FourthHold = max(diff(edges));
            rows{k} = row;
            writetable(trace,fullfile(path,"trace-"+row.CaseId+".csv"))
        end
        results = vertcat(rows{:});
        writetable(results,fullfile(path,"episodes.csv"))
    end

    function update(outcome,pending)
        available = prior.availableSteps-used-pending;
        assert(available>=0)
        writeRunMetadata(folder,struct("outcome",outcome,"approvedTotal",cfg.budget, ...
            "confirmedBeforeFocus",prior.previousConfirmedSteps+prior.campaignSteps, ...
            "priorInterruptedUpperBound",prior.previousInterruptedUpperBound,"focusSteps",used, ...
            "pendingUpperBound",pending,"availableSteps",available,"bestCheckpoint",best, ...
            "assessmentSeedOpened",false));
        if ~isempty(bestRows)
            writetable(bestRows,fullfile(folder,"best-episodes.csv"))
        end
    end
end
