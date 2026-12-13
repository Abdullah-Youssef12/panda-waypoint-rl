function folder = run_sac_campaign(preflightOnly,resumeFolder)
% Spend the existing allowance on development without opening seed 301.
arguments
    preflightOnly (1,1) logical = false
    resumeFolder (1,1) string = ""
end
cfg = projectConfig;
model = pandaModel(cfg);
folder = resumeFolder;
if folder==""
    folder = makeRunFolder("sac-campaign");
end
fprintf("Campaign directory: %s\n",folder)
confirmed = 150000;
interruptedReserve = 5000;
allowance = cfg.budget-confirmed-interruptedReserve;
assert(allowance==145000)
used = 0;
reserve = 15000;
round = 0;
stages = {cfg,cfg,cfg};
stages{1}.curriculumWaypoints = 1;
stages{1}.maxSteps = 150;
stages{1}.segmentRange(2,:) = [0.024 0.052];
stages{1}.stageOneTrainingRange = [0.022 0.032];
stages{2}.curriculumWaypoints = 2;
stages{2}.maxSteps = 275;
stages{2}.segmentRange(2,:) = [0.032 0.075];
stages{3}.curriculumWaypoints = 4;
axes = [1 -1 0 0;0 0 1 -1;0 0 0 0];
gateSeeds = cfg.trainSeeds+10000;
developmentSeed = 12033;
assert(~ismember(cfg.evaluationSeed,[cfg.trainSeeds gateSeeds developmentSeed cfg.validationSeed]))
if resumeFolder~=""
    assert(~preflightOnly)
    [candidate,bank,gate,used,round,remaining] = recoverFourWaypoint(folder,cfg,allowance);
    reserve = 0;
    [candidate,~] = trainToGate(candidate,3,bank,gate,remaining,false);
    if candidate.streak<2
        writeStatus("missed_stage_3_gate",candidate.score.Checkpoint)
        return
    end
    finishFullTask(candidate,bank,gate)
    return
end
original = load(fullfile("output","sac-fresh-sequence-20261211-182834-925", ...
    "stage-1-cases.mat"),"gateCases","gateSeed");
gate1 = sampleCases(model,stages{1},gateSeeds(1),12,2,repmat(axes,1,3));
assert(original.gateSeed==gateSeeds(1) && isequaln(original.gateCases,gate1))
fixture = sampleCases(model,cfg,cfg.validationSeed,1,3);
[checks,~] = checkTransactions(model,cfg,fixture);
assert(all(checks.Status=="PASS"))
writetable(checks,fullfile(folder,"environment-checks.csv"));
validation20 = validate_stage_one(20);
validation60 = validate_stage_one(60);
save(fullfile(folder,"protocol.mat"),"cfg","stages","gateSeeds","developmentSeed", ...
    "gate1","validation20","validation60","allowance")
writeStatus("preflight_passed","")
if preflightOnly
    return
end

replays = ["uniform","uniform-her","prioritized-her"];
names = compose("candidate-%d",1:6);
pool = repmat(struct("name","","agent",[],"randomState",[],"resetCursor",0, ...
    "relabeledByDirection",zeros(1,4),"replay","","weight",0,"streak",0, ...
    "score",[]),1,6);
stageOneCases = sampleStageOneReset(model,stages{1},cfg.trainSeeds(1),1);
scoreRows = cell(6,1);
for k = 1:6
    pool(k).name = names(k);
    pool(k).replay = replays(ceil(k/2));
    pool(k).weight = 20+40*mod(k+1,2);
    [entry,scoreRows{k}] = runBlock(pool(k),1,stageOneCases,gate1,"screen");
    pool(k) = entry;
end
order = ranking(pool);
writetable(vertcat(scoreRows{:}),fullfile(folder,"screening.csv"));
shortlist = pool(order(1:2));
clear pool
for check = 1:2
    for k = 1:2
        if shortlist(k).streak<2
            shortlist(k) = runBlock(shortlist(k),1,stageOneCases,gate1,"confirm");
        end
    end
end
order = ranking(shortlist);
qualified = order([shortlist(order).streak]>=2);
if ~isempty(qualified)
    order = qualified;
end
candidate = shortlist(order(1));
if candidate.streak<2 && nearGate(candidate)
    [candidate,reserve] = trainToGate(candidate,1,stageOneCases,gate1,reserve,true);
end
if candidate.streak<2
    writeStatus("missed_one_waypoint_gate",candidate.score.Checkpoint)
    return
end

for stage = 2:3
    reset(candidate.agent.ExperienceBuffer)
    candidate.resetCursor = 0;
    candidate.randomState = [];
    candidate.streak = 0;
    geometry = max(stage,2);
    bank = sampleCases(model,stages{stage},cfg.trainSeeds(stage),64,geometry,repmat(axes,1,16));
    gate = sampleCases(model,stages{stage},gateSeeds(stage),12,geometry,repmat(axes,1,3));
    save(fullfile(folder,compose("stage-%d-cases.mat",stage)),"bank","gate")
    caps = [0 25000 55000];
    [candidate,~] = trainToGate(candidate,stage,bank,gate,caps(stage),false);
    if candidate.streak<2 && nearGate(candidate)
        [candidate,reserve] = trainToGate(candidate,stage,bank,gate,reserve,true);
    end
    if candidate.streak<2
        writeStatus("missed_stage_"+stage+"_gate",candidate.score.Checkpoint)
        return
    end
end

finishFullTask(candidate,bank,gate)

    function finishFullTask(entry,bank,gate)
        development = sampleCases(model,cfg,developmentSeed,30,3);
        save(fullfile(folder,"four-waypoint-development-cases.mat"),"development","developmentSeed")
        scored = finalReplay(entry,"development",development);
        if nnz(scored.Success)<24 && nnz(scored.Success)>=20 && ...
                ~any(scored.JointLimit | scored.Collision) && reserve>=10000
            entry.streak = 0;
            [entry,reserve] = trainToGate(entry,3,bank,gate,reserve,true);
            if entry.streak>=2
                scored = finalReplay(entry,"development-after-reserve",development);
            end
        end
        if entry.streak>=2 && nnz(scored.Success)>=24 && ~any(scored.JointLimit | scored.Collision)
            writeStatus("development_readiness_passed",entry.score.Checkpoint)
        else
            writeStatus("development_readiness_missed",entry.score.Checkpoint)
        end
    end

    function [entry,score] = runBlock(entry,stage,bank,gate,label)
        budget = 5000;
        assert(used+budget<=allowance)
        round = round+1;
        path = fullfile(folder,compose("%02d-%s-stage%d-%s",round,entry.name,stage,label));
        mkdir(path)
        stageCfg = stages{stage};
        if stage==1
            stageCfg.reward.progressPerMetre = entry.weight;
        end
        % Pending blocks are reserved until an actual count is durable.
        writeRunMetadata(path,struct("priorCampaignSteps",used,"pendingStepUpperBound",budget, ...
            "seeds",[cfg.agentSeed cfg.trainSeeds(stage) gateSeeds(stage)],"stage",stage, ...
            "replay",entry.replay,"configuration",stageCfg),"request.json");
        [entry,actual] = sacCampaignBlock(entry,stageCfg,model,bank,cfg.trainSeeds(stage),budget,path);
        used = used+actual;
        response = checkAction(entry.agent,model,stageCfg,gate(1));
        scored = scoreCases(entry.agent,model,stageCfg,gate,path);
        directions = repmat(["+X";"-X";"+Y";"-Y"],3,1);
        hits = accumarray(repmat((1:4).',3,1),double(scored.Success),[4 1]);
        success = nnz(scored.Success);
        violations = nnz(scored.JointLimit | scored.Collision);
        if success>=10 && all(hits>=2) && violations==0
            entry.streak = entry.streak+1;
        else
            entry.streak = 0;
        end
        scored.Direction = directions;
        writetable(scored,fullfile(path,"episodes.csv"));
        checkpoint = fullfile(path,"policy.mat");
        score = table(entry.name,stage,entry.replay,stageCfg.reward.progressPerMetre,used, ...
            violations,success,nnz(scored.Reached),mean(scored.LongestHoldSteps), ...
            mean(scored.ClosestErrorM),response,entry.streak,checkpoint, ...
            VariableNames=["Candidate","Stage","Replay","ProgressWeight","CampaignSteps","Violations", ...
            "FullRoutes","Reached","MeanLongestHold","MeanClosestErrorM","OffsetFlipMaxActionChangeRad", ...
            "ConsecutivePasses","Checkpoint"]);
        entry.score = score;
        agent = entry.agent;
        metadata = struct("method","sac","mode","provisional","configuration",stageCfg, ...
            "actionScale",stageCfg.maxIncrement,"score",score,"trainingSeed",cfg.trainSeeds(stage), ...
            "gateSeed",gateSeeds(stage),"sharedSource",sharedSourceFingerprint, ...
            "randomState",entry.randomState,"resetCursor",entry.resetCursor);
        save(checkpoint,"agent","metadata","-v7.3")
        writetable(score,fullfile(path,"score.csv"));
        writeStatus("running",checkpoint)
        fprintf("%s stage %d %s: %d/12 routes, %d/12 reached, %d violations, %d campaign steps\n", ...
            entry.name,stage,label,success,score.Reached,violations,used)
    end

    function [entry,left] = trainToGate(entry,stage,bank,gate,cap,isReserve)
        left = cap;
        label = "transfer";
        if isReserve
            label = "reserve";
        end
        while left>=5000 && entry.streak<2
            entry = runBlock(entry,stage,bank,gate,label);
            left = left-5000;
        end
    end

    function scored = finalReplay(entry,label,development)
        path = fullfile(folder,label);
        mkdir(path)
        frozen = load(entry.score.Checkpoint,"agent");
        scored = scoreCases(frozen.agent,model,cfg,development,path);
        writetable(scored,fullfile(path,"episodes.csv"));
        metrics = ["Success","Waypoints","FinalErrorM","MeanErrorM","MaxErrorM","JointLimit","Collision", ...
            "MeanIncrementRad","MaxIncrementRad","SquaredActionChangeRad2","SimulatedSeconds","WallSeconds"];
        values = cellfun(@double,table2cell(scored(:,metrics)));
        writetable(table(metrics.',mean(values,1).',std(values,0,1).', ...
            VariableNames=["Metric","Mean","SD"]),fullfile(path,"summary.csv"));
        fprintf("Frozen 30-case development replay: %d/30 complete routes\n",nnz(scored.Success))
    end

    function writeStatus(outcome,checkpoint)
        writeRunMetadata(folder,struct("outcome",outcome,"approvedTotal",cfg.budget, ...
            "previousConfirmedSteps",confirmed,"previousInterruptedUpperBound",interruptedReserve, ...
            "campaignSteps",used,"availableSteps",allowance-used,"checkpoint",checkpoint, ...
            "assessmentSeedOpened",false,"reserveRemaining",reserve));
    end
end

function [candidate,bank,gate,used,round,remaining] = recoverFourWaypoint(folder,cfg,allowance)
% Recover only the same campaign after an incomplete four-waypoint block.
status = jsondecode(fileread(fullfile(folder,"metadata.json")));
assert(string(status.outcome)=="running" && ~status.assessmentSeedOpened)
protocol = load(fullfile(folder,"protocol.mat"),"cfg","allowance");
assert(isequaln(protocol.cfg,cfg) && protocol.allowance==allowance)
checkpoint = load(status.checkpoint,"agent","metadata");
assert(checkpoint.metadata.score.Stage==3)
stageCases = load(fullfile(folder,"stage-3-cases.mat"),"bank","gate");
bank = stageCases.bank;
gate = stageCases.gate;
used = 0;
stageUsed = 0;
resetCursor = 0;
round = 0;
blocks = dir(fullfile(folder,"*","request.json"));
assert(~isempty(blocks))
for k = 1:numel(blocks)
    path = blocks(k).folder;
    [~,label] = fileparts(path);
    round = max(round,sscanf(label,'%d',1));
    request = jsondecode(fileread(fullfile(path,"request.json")));
    actual = fullfile(path,"actual-steps.csv");
    interrupted = fullfile(path,"interrupted-steps.csv");
    if isfile(actual)
        count = readtable(actual).actual;
    elseif isfile(interrupted)
        count = readtable(interrupted).actual;
    else
        count = request.pendingStepUpperBound;
    end
    assert(isscalar(count) && count>=0 && count<=request.pendingStepUpperBound)
    used = used+count;
    if request.stage==3
        stageUsed = stageUsed+count;
        episodes = fullfile(path,"training-episodes.csv");
        if isfile(episodes)
            resetCursor = resetCursor+height(readtable(episodes));
        else
            % Skip unused draws conservatively when episode count was lost.
            resetCursor = resetCursor+count;
        end
    end
end
remaining = min([55000-stageUsed,allowance-used]);
assert(remaining>=0)
restartSeed = cfg.trainSeeds(3)+20000+round;
rng(restartSeed,"twister")
candidate = struct("name",string(checkpoint.metadata.score.Candidate),"agent",checkpoint.agent, ...
    "randomState",rng,"resetCursor",resetCursor,"relabeledByDirection",zeros(1,4), ...
    "replay",string(checkpoint.metadata.score.Replay),"weight",20,"streak",0, ...
    "score",checkpoint.metadata.score);
writeRunMetadata(folder,struct("checkpoint",status.checkpoint,"chargedCampaignSteps",used, ...
    "chargedFourWaypointSteps",stageUsed,"recoveryRngSeed",restartSeed, ...
    "resetCursor",resetCursor,"remainingFourWaypointSteps",remaining),compose("recovery-%02d.json",round));
fprintf("Resuming four-waypoint training at %d charged campaign steps; up to %d stage steps remain.\n",used,remaining)
end

function yes = nearGate(entry)
yes = entry.score.Violations==0 && entry.score.FullRoutes>=8;
end

function order = ranking(pool)
score = vertcat(pool.score);
% Stable ties follow candidate order. No evaluation return enters the ranking.
values = [score.Violations,-score.FullRoutes,-score.Reached,-score.MeanLongestHold,score.MeanClosestErrorM];
[~,order] = sortrows(values);
end

function scored = scoreCases(agent,model,cfg,cases,path)
policy = frozenController(agent,cfg.maxIncrement);
rows = cell(numel(cases),1);
for k = 1:numel(cases)
    [row,trace] = rolloutCase(policy,model,cfg,cases(k));
    events = find(trace.WaypointEvent);
    assert(isequal(trace.ActiveWaypoint(events).',1:row.Waypoints))
    holds = zeros(1,4);
    for n = 1:numel(events)
        span = events(n)-cfg.holdSteps+1:events(n);
        assert(all(trace.HoldEvent(span)==1 & trace.ActiveWaypoint(span)==n ...
            & trace.ErrorM(span)<=cfg.positionTolerance))
        holds(n) = numel(span);
    end
    first = trace.ActiveWaypoint==1;
    progress = oneWaypointProgress(trace.ErrorM(first),trace.HoldEvent(first),holds(1)>0,cfg.positionTolerance);
    rows{k} = [row,progress,array2table(holds,VariableNames=compose("Hold%dSteps",1:4))];
    writetable(trace,fullfile(path,"trace-"+cases(k).id+".csv"));
end
scored = vertcat(rows{:});
end

function response = checkAction(agent,model,cfg,caseData)
env = makeWaypointEnv(model,cfg,@()caseData, ...
    @(a,s)taskStep(cfg.maxIncrement.*a(:),s,model,cfg),ones(7,1));
obs = reset(env);
greedy = getGreedyPolicy(agent);
raw = getAction(greedy,{obs});
[~,~,~,state] = step(env,raw{1});
controller = frozenController(agent,cfg.maxIncrement);
assert(max(abs(double(state.requested)-double(controller(obs,[]))))<1e-8)
flipped = obs;
flipped(8:10) = -flipped(8:10);
response = max(abs(double(controller(obs,[]))-double(controller(flipped,[]))));
end
