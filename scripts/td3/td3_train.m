function runDir = td3_train(spec,options)
% Train TD3 through the shared curriculum with telemetry, checkpoints and a safe stop.
% Same cases, seeds, stage budgets and RNG order as train_agent("td3",...): see docs/td3/CONTRACT.md.
% Development only: assessed training stays with train_agent and its cfg.approved gate.
% spec.variant (td3Variant) adds TD3-only wrappers here and nowhere else: action units, input scale,
% the stage-1 case pool, shorter episodes and the time-input floor. Off (struct()), runs 1-3 are unchanged.
arguments
    spec (1,1) struct
    options.RunFolder (1,1) string = ""
end
spec = td3Revalidate(spec);
variant = td3Variant(spec.variant);
cfg = projectConfig;
sharedReward = cfg.reward;
for key = string(fieldnames(spec.rewardOverrides)).'
    cfg.reward.(key) = spec.rewardOverrides.(key);   % TD3-only reward variant, recorded in run.json
end
agent = [];
if spec.resumeFrom~=""   % before any folder is made, so a refused continuation leaves nothing behind
    [agent,ck,ckFolder] = td3LoadCheckpoint(spec.resumeFrom);
    [continueKind,continueNotes] = td3Continuation(ck,spec,cfg,td3SourceSnapshot("").td3Digest);
end

%% 1. Own one run folder
if options.RunFolder==""
    runDir = string(makeRunFolder("td3-"+spec.mode));
else
    % Only a folder made by td3_launch for this spec and not yet used: old evidence is never overwritten.
    runDir = options.RunFolder;
    assert(isfile(fullfile(runDir,"spec.mat")),"td3:run","Not a launch-created run folder: %s",runDir)
end
[~,runId] = fileparts(runDir);
paths = struct("state",fullfile(runDir,"state.json"),"events",fullfile(runDir,"events.csv"), ...
    "episodes",fullfile(runDir,"episodes.csv"),"learning",fullfile(runDir,"learning.csv"), ...
    "stop",fullfile(runDir,"STOP_REQUEST"),"lock",fullfile(runDir,"run.lock"), ...
    "traces",fullfile(runDir,"traces"),"plots",fullfile(runDir,"plots"), ...
    "checkpoints",fullfile(runDir,"checkpoints"));
% Take the lock atomically (create-if-absent): a second writer fails, and an old lock, live or stale,
% is never taken over, so old evidence is never overwritten.
pid = matlabProcessID;
if ~java.io.File(char(paths.lock)).createNewFile()
    other = str2double(strtrim(fileread(paths.lock)));
    error("td3:run","Run %s already has run.lock (process %d, %s); start a new run",runId,other, ...
        ternary(td3ProcessAlive(other),"alive","not running"))
end
writeText(paths.lock,string(pid))
releaseLock = onCleanup(@()deleteIfOwned(paths.lock,pid));
if options.RunFolder~=""
    % Only a folder made by td3_launch for this spec and not yet used.
    assert(isequal(td3Revalidate(load(fullfile(runDir,"spec.mat")).spec),spec),"td3:run", ...
        "The spec saved in %s differs from this spec",runDir)
    used = ["run.json","episodes.csv","events.csv","policy.mat","STOP_REQUEST","checkpoints","emergency"];
    used = used(arrayfun(@(f) isfile(fullfile(runDir,f)) || isfolder(fullfile(runDir,f)),used));
    assert(isempty(used),"td3:run","Run folder %s already holds run data (%s); start a new run",runDir,join(used,", "))
end
if ~isfile(fullfile(runDir,"spec.mat")), save(fullfile(runDir,"spec.mat"),"spec"), end
cellfun(@(p) mkdir(p),{paths.traces,paths.plots,paths.checkpoints});
source = td3SourceSnapshot(runDir);   % TD3 code + config digest, file copies and uncommitted diff
caseDigest = struct;

%% 2. Budget exactly as train_agent
limits = floor(spec.budget*cumsum(cfg.stageShares));
limits(end) = spec.budget;
stageSteps = diff([0,limits]);
assert(numel(stageSteps)==3 && all(stageSteps>0),"Invalid stage allocation")
model = pandaModel(cfg);
unit = 1;   % rad per agent action unit
if variant.actionScale, unit = cfg.maxIncrement; end
prior = rng;
restoreRng = onCleanup(@()rng(prior));
rng(cfg.agentSeed,"twister")

%% 3. Telemetry state shared by the nested callbacks
w = cfg.reward;
traceWidth = 49+13;
status = "starting"; message = ""; errorText = "";
stage = 0; stageUsed = zeros(1,3); globalSteps = 0; episodes = 0; stageEpisode = 0;
learnTotal = 0; criticTotal = 0; actorTotal = 0; learnBase = [0 0 0];
learnBuf = zeros(0,6);              % per learn call: critic1 critic2 actor |TD| target actorUpdated
stopRequested = false; stopReason = "";
rows = zeros(cfg.maxSteps,traceWidth); reasons = strings(cfg.maxSteps,1); epStep = 0;
caseId = ""; recentRows = zeros(0,8);  % Steps Return Success Waypoints Timeout Joint Coll Trunc
startWaypoint = 1; epBarrier = 0; envReward = 0; barrier = 0;   % shared with the nested step/reset
startedText = nowText(); clockStart = tic; trainSeconds = 0; trainStart = tic; recentWall = zeros(0,2);
lastCheckpoint = []; checkpointsDone = 0;
cases = []; counting = false;
allCases = struct;
td3Opts = struct;

episodeHeader = ["Episode","Stage","StageEpisode","GlobalStep","StageStep","Steps","CaseId", ...
    "Return","Outcome","Truncated","Waypoints","FinalDwell","FinalErrorM","MeanErrorM","MinErrorM", ...
    "SaturationFraction","MeanAbsIncrementRad","SquaredActionChangeRad2","RewardProgress", ...
    "RewardHold","RewardWaypoint","RewardSuccess","RewardActionChange","RewardStepCost", ...
    "RewardTimeout","RewardFailure","SimulatedSeconds","WallSeconds","StartWaypoint"];
learningHeader = ["Episode","GlobalStep","LearnCalls","LearnCallsTotal","CriticGradientStepsTotal", ...
    "ActorGradientStepsTotal","CriticLoss1","CriticLoss2","ActorLoss","MeanAbsTDError","MeanTDTarget"];
traceNames = ["Step","ActiveWaypoint","ErrorM","Reward","Done","Dwell",compose("Increment%d",1:7), ...
    compose("Q%d",1:7),"X","Y","Z",compose("Requested%d",1:7),compose("Clipped%d",1:7), ...
    compose("Candidate%d",1:7),"HoldEvent","WaypointEvent","SuccessEvent","TimeoutEvent","Completed", ...
    "Stage","Episode","GlobalStep","ErrorBeforeM","RewardProgress","RewardHold","RewardWaypoint", ...
    "RewardSuccess","RewardActionChange","RewardStepCost","RewardTimeout","RewardFailure","Truncated"];
writeText(paths.episodes,strjoin(episodeHeader,",")+newline)
writeText(paths.learning,strjoin(learningHeader,",")+newline)
writeText(fullfile(paths.traces,"index.csv"),"Episode,Stage,CaseId,File,Outcome,Steps,GlobalStep"+newline)
writeText(paths.events,"Time,GlobalStep,Event,Detail"+newline)

%% 3b. Continue from a checkpoint: the kind follows td3Continuation (resume, continue-nonexact, warm-start)
resume = struct("kind","fresh","from","","fromRun","","fromGlobalSteps",0,"parent",[], ...
    "notes",{{}},"missing",{{}});
startStage = 1; restoredRng = []; justResumed = false;
if spec.resumeFrom~=""
    resume.kind = continueKind; resume.notes = cellstr(continueNotes);
    resume.from = ckFolder; resume.fromRun = string(ck.runId); resume.fromGlobalSteps = ck.globalSteps;
    % The parent's own position and counters, kept apart from this run's.
    resume.parent = struct("checkpoint",string(ck.id),"kind",string(ck.kind),"stage",ck.stage, ...
        "stageUsed",ck.stageUsed,"globalSteps",ck.globalSteps,"episode",ck.episode, ...
        "learnCallsTotal",ck.learnCallsTotal,"criticGradientStepsTotal",ck.criticGradientStepsTotal, ...
        "actorGradientStepsTotal",ck.actorGradientStepsTotal);
    if resume.kind~="warm-start"
        stageUsed = ck.stageUsed; globalSteps = ck.globalSteps; episodes = ck.episode;
        learnTotal = ck.learnCallsTotal; criticTotal = ck.criticGradientStepsTotal;
        actorTotal = ck.actorGradientStepsTotal;
        checkpointsDone = floor(globalSteps/spec.checkpointEvery);
        startStage = ck.stage+(stageUsed(ck.stage)>=stageSteps(ck.stage));
        if startStage==ck.stage
            restoredRng = ck.rngState;
            stageEpisode = ck.stageEpisode;
            justResumed = true;   % its learning row was written before the checkpoint
            resume.missing = ["train() starts a new call for the rest of the stage, so MATLAB's own " + ...
                "loop counters restart (exploration noise and update phase differ)", ...
                ternary(ck.kind=="stop","the episode cut by the stop was stored as terminal","")];
            resume.missing = cellstr(resume.missing(resume.missing~=""));
        end
    else
        td3ApplyOverrides(agent,spec.overrides,true);   % defaults plus this spec's overrides
        resume.missing = {'counters, curriculum and stage budgets restart at stage 1', ...
            'agent options rebuilt from the R2026a defaults plus this spec''s overrides'};
    end
    keepFullState(agent)
    td3Opts = td3OptionStruct(agent.AgentOptions);
    writeRunJson()
end

try
    %% 4. Train each stage with one train() call, like train_agent
    setStatus("running",ternary(resume.kind=="fresh","Preparing stage 1", ...
        compose("Preparing stage %d (%s from %s)",startStage,resume.kind,resume.fromRun)))
    logEvent("start",spec.mode+" "+spec.name+", budget "+spec.budget+", "+resume.kind)
    for stage = 1:3
        if stage<startStage
            continue
        end
        if stage==1 && variant.stage1Pool>0
            % A new stage-1 route every episode: N cases of the training seed with the stage-1
            % geometry. sampleCases' stage 2 uses the same ranges without stage 1's one-case repeat.
            assert(isequal(cfg.segmentRange(1,:),cfg.segmentRange(2,:)),"td3:variant", ...
                "Stage 1 and 2 geometry differ; the stage-1 pool needs them equal")
            cases = td3Cases(model,cfg,cfg.trainSeeds(1),variant.stage1Pool,2);
        else
            cases =td3Cases(model,cfg,cfg.trainSeeds(stage),1+49*(stage>1),stage);   % cached sampleCases
        end
        allCases.("stage"+stage) = arrayfun(@(c) struct("id",c.id,"q0",c.q0.',"targets",c.targets.'),cases);
        rng(cfg.trainSeeds(stage),"twister")
        counting = false;   % rlFunctionEnv calls reset and step once to validate: not training
        limit = cfg.maxIncrement./unit;   % 0.01 rad, or 1 agent unit under actionScale
        env = rlFunctionEnv(rlNumericSpec([20 1]), ...
            rlNumericSpec([7 1],LowerLimit=-limit,UpperLimit=limit),@step,@reset);
        if isempty(agent)
            rng(cfg.agentSeed,"twister")
            agent = td3MakeAgent(env,cfg,variant,model);   % makeTD3 itself unless inputScale
            keepFullState(agent)
            td3ApplyOverrides(agent,spec.overrides);
            td3Opts = td3OptionStruct(agent.AgentOptions);
            writeRunJson()
            rng(cfg.trainSeeds(stage),"twister")
        end
        writeJson(fullfile(runDir,"cases.json"),allCases)
        caseDigest.("stage"+stage) = td3Hash(jsonencode(allCases.("stage"+stage)));
        writeRunJson()   % case identity per stage
        if stage==startStage && ~isempty(restoredRng)
            rng(restoredRng)    % mid-stage resume: the RNG as it was at the checkpoint boundary
        else
            stageEpisode = 0;
        end
        opts = rlTrainingOptions(MaxEpisodes=stageSteps(stage),MaxStepsPerEpisode=cfg.maxSteps, ...
            StopTrainingCriteria="Custom",StopTrainingValue=@shouldStop, ...
            Verbose=spec.monitor,Plots=ternary(spec.monitor,"training-progress","none"), ...
            SimulationStorageType="none");
        logger = rlDataLogger();
        logger.LoggingOptions.LoggingDirectory = fullfile(tempdir,"td3-logger-"+runId);
        logger.AgentLearnFinishedFcn = @learned;
        setStatus("running",compose("Stage %d running",stage))
        logEvent("stage-start",compose("stage %d, %d steps, seed %d",stage,stageSteps(stage),cfg.trainSeeds(stage)))
        learnBase = [learnTotal criticTotal actorTotal];   % MATLAB restarts its counts in every train() call
        counting = true; trainStart = tic;
        train(agent,env,opts,Logger=logger);
        counting = false; trainSeconds = trainSeconds+toc(trainStart);
        flushLearning()
        stagePlot()
        if stageUsed(stage)<stageSteps(stage)
            % Stopped early (stop file or the native monitor's Stop button): keep the agent.
            if ~stopRequested
                stopRequested = true; stopReason = "monitor or train() returned early";
            end
            logEvent("stopped",compose("stage %d at %d/%d steps: %s",stage,stageUsed(stage),stageSteps(stage),stopReason))
            saveCheckpoint("stop")
            setStatus("stopped",compose("Stopped in stage %d at global step %d",stage,globalSteps))
            return
        end
        logEvent("stage-end",compose("stage %d complete, %d steps",stage,stageUsed(stage)))
        saveCheckpoint("stage-end")
    end

    %% 5. Save the final policy with the same metadata fields as train_agent
    metadata = struct("method","td3","mode",ternary(spec.mode=="smoke","smoke","development"), ...
        "configuration",cfg,"stageSteps",stageSteps,"trainingSeconds",trainSeconds,"wallSeconds",toc(clockStart), ...
        "matlab",version,"computer",computer,"sharedSource",sharedSourceFingerprint, ...
        "processor",getenv("PROCESSOR_IDENTIFIER"),"td3RunId",runId,"td3Spec",spec,"td3Resume",resume, ...
        "agentOptions",td3Opts);
    metadata = writeRunMetadata(runDir,metadata);
    save(fullfile(runDir,"policy.mat"),"agent","metadata")
    logEvent("completed",compose("%d steps, %.1f s",globalSteps,toc(clockStart)))
    setStatus("completed","All stages used their full budget; policy.mat saved")
catch err
    % An error can land between a step's counters and MATLAB storing that transition, so this is not
    % a consistent boundary: the last promoted checkpoint stays the resumable one. The agent is kept
    % only as a non-resumable dump outside checkpoints/. The original error is always rethrown.
    errorText = string(err.message);
    try logEvent("failed",errorText); catch; end
    try
        if ~isempty(agent) && globalSteps>0
            dump = fullfile(runDir,"emergency"); mkdir(dump);
            note = struct("resumable",false,"reason","training error; not a consistent boundary", ...
                "error",errorText,"globalSteps",globalSteps,"episode",episodes, ...
                "lastCheckpoint",lastCheckpoint,"savedAt",nowText());
            save(fullfile(dump,"agent.mat"),"agent","note")
            writeJson(fullfile(dump,"emergency.json"),note)
            logEvent("emergency-dump","emergency/agent.mat (not resumable)")
        end
    catch
    end
    try setStatus("failed","Training error: "+errorText); catch; end
    rethrow(err)
end

%% Nested callbacks and helpers
    function [obs,state] = reset
        if counting
            if stageEpisode>0 && ~justResumed
                flushLearning()
                if globalSteps>=spec.checkpointEvery*(checkpointsDone+1)
                    saveCheckpoint("periodic")
                end
            end
            justResumed = false;   % the env's validation reset (counting false) must not clear it
        end
        c = cases(randi(numel(cases)));
        [obs,state] = taskReset(model,c,cfg);
        startWaypoint = 1; epBarrier = 0;
        if any(variant.shortEpisodes>0)   % one extra draw per episode, only under this variant
            u = rand;
            if u<variant.shortEpisodes(1)
                startWaypoint = 4;
            elseif u<sum(variant.shortEpisodes)
                startWaypoint = 3;
            end
            if startWaypoint>1
                [obs,state] = td3StartAt(state,c,startWaypoint,model,cfg);
            end
        end
        obs = td3Observe(obs,variant);
        caseId = string(state.caseId);
        epStep = 0; epBarrier = 0;
    end

    function [obs,reward,done,state] = step(action,state)
        old = state;
        requested = td3FilterAction(unit.*action,state.previous,variant.actionFilter);
        [obs,reward,done,state] = taskStep(requested,state,model,cfg);   % rad
        obs = td3Observe(obs,variant);
        if ~counting
            return
        end
        epStep = epStep+1; stageUsed(stage) = stageUsed(stage)+1; globalSteps = globalSteps+1;
        % Reward terms, checked against taskStep's own reward (diagnostic, never fed back).
        before = norm(old.targets(:,old.active)-old.position);
        terms = zeros(1,8);
        if any(state.reason==["joint_limit","self_collision"])
            terms(8) = -w.failure;
        else
            terms(1:7) = [w.progressPerMetre*(before-state.error), w.hold*state.holdEvent, ...
                w.waypoint*state.waypointEvent, w.success*state.successEvent, ...
                -w.actionChange*sum((state.previous-old.previous).^2), -w.stepCost, ...
                -w.timeout*state.timeoutEvent];
        end
        assert(abs(sum(terms)-reward)<=1e-9,"td3:reward","Reward terms do not add up at step %d",globalSteps)
        envReward = reward;   % traces and episodes.csv keep the shared env reward
        if variant.limitBarrier(1)>0   % run 5: TD3-only soft limit penalty, training reward only
            barrier = td3LimitBarrier(state.q,model,variant.limitBarrier);
            reward = reward-barrier; epBarrier = epBarrier+barrier;
        end
        if mod(globalSteps,20)==0 && ~stopRequested && isfile(paths.stop)
            stopRequested = true; stopReason = "STOP_REQUEST file";
            setStatus("stopping","Stop requested; ending the current episode")
            logEvent("stop-requested",stopReason)
        end
        truncated = ~done && (stageUsed(stage)>=stageSteps(stage) || stopRequested);
        done = done || truncated;
        rows(epStep,:) = [epStep, old.active, state.error, envReward, double(done), state.dwell, ...
            state.previous.', state.q.', state.position.', state.requested.', state.clipped.', ...
            state.candidate.', state.holdEvent, state.waypointEvent, state.successEvent, ...
            state.timeoutEvent, state.completed, stage, episodes+1, globalSteps, before, terms, double(truncated)];
        reasons(epStep) = state.reason;
        if done
            finishEpisode(state,truncated)
        end
    end

    function finishEpisode(state,truncated)
        episodes = episodes+1; stageEpisode = stageEpisode+1;
        n = epStep; r = rows(1:n,:);
        outcome = state.reason;
        if truncated
            outcome = "truncated";
            reasons(n) = "truncated";
        end
        inc = r(:,7:13);
        values = {episodes,stage,stageEpisode,globalSteps,stageUsed(stage),n,caseId, ...
            sum(r(:,4)),outcome,double(truncated),state.completed,state.dwell,state.error, ...
            mean(r(:,3)),min(r(:,3)),mean(abs(inc)>=0.0099,"all"),mean(abs(inc),"all"), ...
            sum(diff([zeros(1,7);inc],1,1).^2,"all")};
        values = [values, num2cell(sum(r(:,54:61),1)), {n*cfg.dt, toc(clockStart), startWaypoint}];
        appendLine(paths.episodes,csvLine(values))
        if variant.limitBarrier(1)>0   % run 5: the TD3-only penalty per episode (training return = Return - Barrier)
            barrierFile = fullfile(runDir,"barrier.csv");
            if ~isfile(barrierFile), appendLine(barrierFile,csvLine({"Episode","GlobalStep","Barrier"})), end
            appendLine(barrierFile,csvLine({episodes,globalSteps,epBarrier}))
        end
        recentRows(end+1,:) = [n sum(r(:,4)) outcome=="success" state.completed outcome=="timeout" ...
            outcome=="joint_limit" outcome=="self_collision" truncated];
        recentWall(end+1,:) = [n trainingSeconds()];
        recentRows = recentRows(max(1,end-19):end,:);
        recentWall = recentWall(max(1,end-20):end,:);
        keep = mod(episodes,spec.traceEvery)==0 || spec.traceEvery==1 || truncated && stageUsed(stage)>=stageSteps(stage);
        if keep
            name = compose("ep-%06d.csv",episodes);
            t = array2table(r,VariableNames=traceNames);
            t = addvars(t,reasons(1:n),Before="Truncated",NewVariableNames="Reason");
            writetable(t,fullfile(paths.traces,name))
            appendLine(fullfile(paths.traces,"index.csv"), ...
                csvLine({episodes,stage,caseId,"traces/"+name,outcome,n,globalSteps}))
        end
        if outcome~="truncated" || ~stopRequested
            message = compose("Stage %d, episode %d: %s",stage,episodes,outcome);
        end
        setStatus(status,message)
    end

    function data = learned(d)
        learnTotal = learnBase(1)+double(d.AgentLearnCount);
        criticTotal = learnBase(2)+double(d.CriticGradientStepCount);
        actorTotal = learnBase(3)+double(d.ActorGradientStepCount);
        loss = double(d.CriticLoss);
        if isscalar(loss), loss = [loss loss]; end
        actorLoss = NaN; updated = 0;
        if ~isempty(d.ActorLoss), actorLoss = double(d.ActorLoss); updated = 1; end
        learnBuf(end+1,:) = [loss(1) loss(2) actorLoss mean(abs(double(d.TDError))) mean(double(d.TDTarget)) updated];
        data = [];
    end

    function flushLearning
        if episodes==0
            return
        end
        b = learnBuf; learnBuf = zeros(0,6);
        if isempty(b)
            vals = {episodes,globalSteps,0,learnTotal,criticTotal,actorTotal,NaN,NaN,NaN,NaN,NaN};
        else
            a = b(b(:,6)==1,3);
            vals = {episodes,globalSteps,size(b,1),learnTotal,criticTotal,actorTotal, ...
                mean(b(:,1)),mean(b(:,2)),meanOrNaN(a),mean(b(:,4)),mean(b(:,5))};
        end
        appendLine(paths.learning,csvLine(vals))
    end

    function tf = shouldStop(varargin)
        tf = stageUsed(stage)>=stageSteps(stage) || stopRequested;
    end

    function saveCheckpoint(kind)
        info = td3SaveCheckpoint(agent,runDir,struct("kind",kind,"stage",stage, ...
            "stageSteps",stageUsed(stage),"stageUsed",stageUsed,"globalSteps",globalSteps, ...
            "episode",episodes,"stageEpisode",stageEpisode,"learnCallsTotal",learnTotal,"criticGradientStepsTotal",criticTotal, ...
            "actorGradientStepsTotal",actorTotal,"rngState",rng,"runId",runId, ...
            "spec",spec,"stageBudget",stageSteps,"configuration",cfg, ...
            "td3Digest",source.td3Digest,"caseDigest",caseDigest));
        checkpointsDone = max(checkpointsDone,floor(globalSteps/spec.checkpointEvery));
        lastCheckpoint = struct("id",info.id,"globalSteps",globalSteps,"savedAt",info.savedAt);
        logEvent("checkpoint",info.id+" ("+kind+")")
        setStatus(status,message)
    end

    function stagePlot
        t = readtable(paths.episodes,TextType="string");
        t = t(t.Stage==stage,:);
        fig = figure(Visible="off",Color="white",Theme="light");
        plot(t.StageStep,t.Return,".-")
        hold on
        if height(t)>=5
            plot(t.StageStep,movmean(t.Return,[9 0]),LineWidth=1.5)
            legend(["Episode return","Mean of last 10"],Location="best")
        end
        xlabel("Environment steps in stage"); ylabel("Episode return")
        title(compose("TD3 %s stage %d (%s)",spec.mode,stage,spec.name))
        exportgraphics(fig,fullfile(paths.plots,compose("stage-%d.png",stage)))
        close(fig)
    end

    function setStatus(newStatus,text)
        status = newStatus; message = text;
        recent = struct("window",size(recentRows,1),"meanReturn",meanOrNaN(recentRows(:,2)), ...
            "successRate",meanOrNaN(recentRows(:,3)),"meanWaypoints",meanOrNaN(recentRows(:,4)), ...
            "timeouts",sum(recentRows(:,5)),"jointLimits",sum(recentRows(:,6)), ...
            "collisions",sum(recentRows(:,7)),"truncated",sum(recentRows(:,8)));
        rate = NaN;
        if size(recentWall,1)>=2
            rate = sum(recentWall(2:end,1))/max(eps,recentWall(end,2)-recentWall(1,2));
        end
        s = struct("schema","td3-state/1","runId",runId,"mode",spec.mode,"name",spec.name, ...
            "status",status,"stage",stage,"stageBudget",stageSteps,"stageStepsDone",stageUsed, ...
            "globalSteps",globalSteps,"budget",spec.budget,"episodes",episodes, ...
            "learnCalls",learnTotal,"criticGradientSteps",criticTotal,"actorGradientSteps",actorTotal, ...
            "wallSeconds",toc(clockStart),"trainingSeconds",trainingSeconds(),"stepsPerSecond",rate,"recent",recent, ...
            "lastCheckpoint",lastCheckpoint,"stopRequested",stopRequested,"message",message, ...
            "error",errorText,"pid",pid,"startedAt",startedText,"updatedAt",nowText());
        writeJson(paths.state,s)
    end

    function writeRunJson
        o = struct("schema","td3-run/1","runId",runId,"mode",spec.mode,"name",spec.name, ...
            "createdAt",startedText,"spec",spec,"stageSteps",stageSteps,"budget",spec.budget, ...
            "seeds",struct("agent",cfg.agentSeed,"train",cfg.trainSeeds),"configuration",cfg, ...
            "agentOptions",td3Opts,"overrides",spec.overrides,"rewardOverrides",spec.rewardOverrides, ...
            "sharedReward",sharedReward,"rewardDiffersFromShared",~isequal(cfg.reward,sharedReward), ...
            "resume",resume,"monitor",spec.monitor, ...
            "matlab",version,"computer",computer,"processor",getenv("PROCESSOR_IDENTIFIER"), ...
            "cores",feature("numcores"),"sharedSource",sharedSourceFingerprint, ...
            "source",source,"caseDigest",caseDigest,"variant",variantRecord());
        writeJson(fullfile(runDir,"run.json"),o)
    end

    function r = variantRecord
        % The resolved variant, its observation scale and the agent's noise in rad (TUNING §9).
        [~,summary] = td3Variant(variant);
        r = struct("settings",variant,"summary",summary,"actionUnitRad",unit(1), ...
            "observationScale",[],"noiseRad",[]);
        if variant.inputScale
            [s,names,why] = td3ObservationScale(model,cfg);
            r.observationScale = struct("input",cellstr(names),"scale",num2cell(s),"reason",cellstr(why));
        end
        if ~isempty(agent)
            x = agent.AgentOptions.ExplorationModel; t = agent.AgentOptions.TargetPolicySmoothModel;
            r.noiseRad = struct("explorationStd",unit(1)*x.StandardDeviation, ...
                "explorationStdMin",unit(1)*x.StandardDeviationMin,"explorationStdDecay",x.StandardDeviationDecayRate, ...
                "targetSmoothStd",unit(1)*t.StandardDeviation,"targetSmoothStdMin",unit(1)*t.StandardDeviationMin, ...
                "targetSmoothLimit",unit(1)*t.UpperLimit);
        end
    end

    function t = trainingSeconds
        % Time inside train() only: case sampling between stages is not training.
        t = trainSeconds+counting*toc(trainStart);
    end

    function logEvent(kind,detail)
        appendLine(paths.events,csvLine({nowText(),globalSteps,kind,detail}))
    end
end

function out = ternary(c,a,b)
if c, out = a; else, out = b; end
end

function m = meanOrNaN(x)
if isempty(x), m = NaN; else, m = mean(x); end
end

function t = nowText
t = string(datetime("now",Format="yyyy-MM-dd'T'HH:mm:ss"));
end

function line = csvLine(values)
parts = strings(1,numel(values));
for k = 1:numel(values)
    v = values{k};
    if isstring(v) || ischar(v)
        v = string(v);
        if contains(v,[",","""",newline]), v = """"+replace(v,"""","""""")+""""; end
        parts(k) = v;
    elseif isnan(v)
        parts(k) = "NaN";
    else
        parts(k) = string(sprintf("%.10g",v));
    end
end
line = strjoin(parts,",")+newline;
end

function appendLine(path,line)
fid = fopen(path,"a","n","UTF-8");
assert(fid>=0,"td3:io","Cannot append to %s",path)
fwrite(fid,char(line),"char");
fclose(fid);
end

function writeText(path,text)
fid = fopen(path,"w","n","UTF-8");
assert(fid>=0,"td3:io","Cannot write %s",path)
fwrite(fid,char(text),"char");
fclose(fid);
end

function writeJson(path,value)
% Write then move, so a reader never sees half a file.
tmp = path+".tmp";
writeText(tmp,string(jsonencode(value,PrettyPrint=true))+newline)
movefile(tmp,path,"f");
end

function deleteIfOwned(path,pid)
if isfile(path) && str2double(strtrim(fileread(path)))==pid
    delete(path)
end
end

function keepFullState(agent)
% MATLAB's default InfoToSave drops the buffer, optimiser and targets; checkpoints need them.
% Serialization only: it does not change learning.
o = agent.AgentOptions;
for name = ["ExperienceBuffer","Optimizer","PolicyState","Target"]
    o.InfoToSave.(name) = true;
end
agent.AgentOptions = o;
end
