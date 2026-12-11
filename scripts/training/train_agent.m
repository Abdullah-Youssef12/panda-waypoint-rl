function runDir = train_agent(method,mode,cfg)
% Train SAC or TD3 through the three shared curriculum stages.
arguments
    method (1,1) string {mustBeMember(method,["sac","td3"])}
    mode (1,1) string {mustBeMember(mode,["smoke","assessed"])} = "smoke"
    cfg (1,1) struct = projectConfig
end

%% 1. Select the allowed budget
% Assessed training stays blocked until the provisional configuration is approved.
if mode=="assessed"
    assert(cfg.approved,"Supply the instructor-confirmed configuration first")
    budget = cfg.budget;
else
    budget = 600;
end
runDir = makeRunFolder(method+"-"+mode);
model = pandaModel(cfg);
prior = rng;
restore = onCleanup(@()rng(prior));
rng(cfg.agentSeed,"twister")
limits = floor(budget*cumsum(cfg.stageShares));
limits(end) = budget;
stageSteps = diff([0,limits]);
assert(numel(stageSteps)==3 && all(stageSteps>0),"Invalid stage allocation")
totalTime = 0;
agent = [];

%% 2. Train on each curriculum stage
for stage = 1:3
    cases = sampleCases(model,cfg,cfg.trainSeeds(stage),1+49*(stage>1),stage);
    rng(cfg.trainSeeds(stage),"twister")
    [env,beginCount] = buildTrainingEnv(model,cfg,cases,stageSteps(stage));
    if isempty(agent)
        rng(cfg.agentSeed,"twister")
        if method=="sac"
            agent = makeSAC(env,cfg);
        else
            agent = makeTD3(env,cfg);
        end
        rng(cfg.trainSeeds(stage),"twister")
    end
    opts = rlTrainingOptions(MaxEpisodes=stageSteps(stage),MaxStepsPerEpisode=cfg.maxSteps, ...
        StopTrainingCriteria="GlobalStepCount",StopTrainingValue=stageSteps(stage), ...
        Verbose=false,Plots="none",SimulationStorageType="none");
    beginCount();
    timer = tic;
    stats = train(agent,env,opts);
    totalTime = totalTime + toc(timer);
    actual = sum(stats.EpisodeSteps);
    if actual~=stageSteps(stage)
        % Keep the partly trained agent before stopping, so a short stage does not lose it.
        save(fullfile(runDir,"stopped-agent.mat"),"agent","stage","actual")
    end
    assert(actual==stageSteps(stage),"Stage %d used %d steps, expected %d", ...
        stage,actual,stageSteps(stage))
    learning = table(stats.EpisodeIndex(:),stats.EpisodeReward(:),stats.EpisodeSteps(:), ...
        cumsum(stats.EpisodeSteps(:)),VariableNames=["Episode","Return","Steps","StageSteps"]);
    writetable(learning,fullfile(runDir,compose("stage-%d.csv",stage)))
    fig = figure(Visible="off");
    plot(learning.StageSteps,learning.Return)
    xlabel("Environment steps in stage")
    ylabel("Episode return")
    title(compose("%s stage %d",upper(method),stage))
    exportgraphics(fig,fullfile(runDir,compose("stage-%d.png",stage)))
    close(fig)
    fprintf("%s stage %d: %d steps (seed %d)\n",method,stage,actual,cfg.trainSeeds(stage))
end

%% 3. Save the frozen policy and provenance
metadata = struct("method",method,"mode",mode,"configuration",cfg,"stageSteps",stageSteps, ...
    "trainingSeconds",totalTime,"matlab",version,"computer",computer, ...
    "sharedSource",sharedSourceFingerprint, ...
    "processor",getenv("PROCESSOR_IDENTIFIER"));
metadata = writeRunMetadata(runDir,metadata);
save(fullfile(runDir,"policy.mat"),"agent","metadata")
end

function [env,beginCount] = buildTrainingEnv(model,cfg,cases,budget)
obs = rlNumericSpec([20 1]);
act = rlNumericSpec([7 1],LowerLimit=-cfg.maxIncrement,UpperLimit=cfg.maxIncrement);
used = 0;
counting = false;
env = rlFunctionEnv(obs,act,@step,@reset);
beginCount = @startCounting;

    function startCounting
        counting = true;
    end

    function [o,s] = reset
        [o,s] = taskReset(model,cases(randi(numel(cases))),cfg);
    end

    function [o,r,done,s] = step(a,s)
        [o,r,done,s] = taskStep(a,s,model,cfg);
        if counting
            used = used+1;
            % End the last partial episode exactly at the stage budget.
            done = done || used==budget;
        end
    end
end
