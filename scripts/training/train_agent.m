function runDir = train_agent(method,mode,cfg)
% Train SAC or TD3 through the three shared curriculum stages.
% smoke: short interface run. pilot: stage 1 only, 30,000 steps, separate seeds.
% main: the common budget under provisional settings. assessed: the same, with approved settings.
arguments
    method (1,1) string {mustBeMember(method,["sac","td3"])}
    mode (1,1) string {mustBeMember(mode,["smoke","pilot","main","assessed"])} = "smoke"
    cfg (1,1) struct = projectConfig
end

%% 1. Select the allowed budget
if mode=="assessed"
    assert(cfg.approved,"Supply the instructor-confirmed configuration first")
end
seeds = cfg.trainSeeds;
agentSeed = cfg.agentSeed;
bankSizes = cfg.bankSizes;
switch mode
    case "smoke"
        stageSteps = [1500 1500 1000];
        cfg.learner.warmStart = 300;
        cfg.checkpointEvery = 1000;
        bankSizes = [8 8 4];
        seeds = cfg.pilotSeed+[10 11 12];
    case "pilot"
        stageSteps = 30000;
        seeds = cfg.pilotSeed;
        agentSeed = cfg.pilotAgentSeed;
        bankSizes = 500;
    otherwise
        limits = round(cfg.budget*cumsum(cfg.stageShares));
        stageSteps = diff([0,limits]);
        assert(sum(stageSteps)==cfg.budget)
end
assert(~any(ismember([cfg.tuningSeed cfg.evaluationSeed cfg.validationSeed],seeds)), ...
    "Training must not use development, tuning or evaluation seeds")
runDir = makeRunFolder(method+"-"+mode+"-"+agentSeed);
mkdir(fullfile(runDir,"policies"))
model = pandaModel(cfg);
prior = rng;
restore = onCleanup(@()rng(prior));
agent = [];
globalStep = 0; episode = 0; trainingSeconds = 0; cutoffs = 0;
nextCheckpoint = cfg.checkpointEvery;
log = fopen(fullfile(runDir,"episodes.csv"),"w");
closing = onCleanup(@()fclose(log));
fprintf(log,"Episode,Stage,StageStep,GlobalStep,CaseId,FirstWaypoint,StartElapsed,Steps,Return," + ...
    "Holds,Termination,FinalErrorM,MinErrorM,MeanAbsIncrement,SquaredActionChange,Seconds\n");

%% 2. Train on each curriculum stage
for stage = 1:numel(stageSteps)
    [cases,starts] = cachedBank(model,cfg,seeds(stage),stage,bankSizes(stage));
    used = 0; resets = 0; counting = false; current = struct;
    env = makeWaypointEnv(model,cfg,@()cases(1),@step,@reset);
    if isempty(agent)
        rng(agentSeed,"twister")
        if method=="sac"
            agent = makeSAC(env,cfg,model);
        else
            agent = makeTD3(env,cfg,model);
        end
    end
    rng(1000*agentSeed+seeds(stage),"twister")
    opts = rlTrainingOptions(MaxEpisodes=stageSteps(stage),MaxStepsPerEpisode=cfg.maxSteps, ...
        StopTrainingCriteria="GlobalStepCount",StopTrainingValue=stageSteps(stage), ...
        Verbose=false,Plots="none",SimulationStorageType="none");
    counting = true;
    timer = tic;
    train(agent,env,opts);
    counting = false;
    trainingSeconds = trainingSeconds+toc(timer);
    assert(used==stageSteps(stage),"Stage %d used %d steps, expected %d",stage,used,stageSteps(stage))
    savePolicy
    saveRetry(fullfile(runDir,compose("agent-stage-%d.mat",stage)),struct("agent",agent, ...
        "stage",stage,"globalStep",globalStep,"randomState",rng,"configuration",cfg))
    fprintf("%s stage %d: %d steps (seed %d), %.0f s so far\n",method,stage,used,seeds(stage),trainingSeconds)
end

%% 3. Save provenance
metadata = struct("method",method,"mode",mode,"configuration",cfg,"stageSteps",stageSteps, ...
    "stageSeeds",seeds,"agentSeed",agentSeed,"bankSizes",bankSizes, ...
    "trainingSeconds",trainingSeconds,"budgetCutoffsStoredAsTerminal",cutoffs, ...
    "matlab",version,"computer",computer,"threads",maxNumCompThreads, ...
    "processor",getenv("PROCESSOR_IDENTIFIER"));
metadata = writeRunMetadata(runDir,metadata);
saveRetry(fullfile(runDir,"run.mat"),struct("metadata",metadata))

    function [obs,state] = reset
        row = starts(1,:);
        if counting
            if globalStep>=nextCheckpoint
                savePolicy
                nextCheckpoint = nextCheckpoint+cfg.checkpointEvery;
            end
            resets = resets+1;
            row = starts(resets,:);
        end
        chosen = cases(row(1));
        [obs,state] = startAtWaypoint(model,chosen,cfg,row(2),row(3),false);
        current = struct("first",row(2),"elapsed",row(3),"return",0,"minimum",state.error, ...
            "increment",0,"change",0,"steps",0,"clock",tic);
    end

    function [obs,reward,done,state] = step(action,state)
        before = state.previous;
        [obs,reward,done,state] = taskStep(cfg.maxIncrement.*double(action(:)),state,model,cfg);
        if ~counting
            return
        end
        used = used+1;
        globalStep = globalStep+1;
        current.steps = current.steps+1;
        current.return = current.return+reward;
        current.minimum = min(current.minimum,state.error);
        current.increment = current.increment+mean(abs(state.previous));
        current.change = current.change+sum((state.previous-before).^2);
        reason = state.reason;
        if ~done && used==stageSteps(stage)
            % train() can only stop on a finished episode. This stores one false terminal per stage.
            done = true; reason = "budget_cutoff"; cutoffs = cutoffs+1;
        end
        if done
            episode = episode+1;
            fprintf(log,"%d,%d,%d,%d,%s,%d,%d,%d,%.8g,%d,%s,%.8g,%.8g,%.8g,%.8g,%.3f\n",episode,stage, ...
                used,globalStep,state.caseId,current.first,current.elapsed,current.steps,current.return, ...
                state.completed,reason,state.error,current.minimum,current.increment/current.steps, ...
                current.change,toc(current.clock));
        end
    end

    function savePolicy
        saveRetry(fullfile(runDir,"policies",compose("policy-%06d.mat",globalStep)), ...
            struct("policy",getGreedyPolicy(agent),"globalStep",globalStep,"method",method))
    end
end

function saveRetry(file,contents) %#ok<INUSD>
% OneDrive can lock a new file briefly. Retry rather than lose a long run.
for attempt = 1:5
    try
        save(file,"-struct","contents","-v7.3")
        return
    catch problem
        pause(2*attempt)
    end
end
rethrow(problem)
end
