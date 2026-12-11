function p = td3_profile_speed(outFile)
% Measure where TD3 training time goes: safety checks, FK, the env step, resets, case building,
% action selection and learning. Changes no setting; uses the shared code as it is.
arguments
    outFile (1,1) string = ""
end
cfg = projectConfig; model = pandaModel(cfg);
timeit_ = @(f,n) medianTime(f,n);

%% 1. Case building (sampleCases) per stage, with its safety-check count
for stage = 1:3
    count = 1+49*(stage>1);
    t = tic; cases{stage} = sampleCases(model,cfg,cfg.trainSeeds(stage),count,stage); %#ok<AGROW>
    p.caseBuild(stage) = struct("stage",stage,"cases",count,"seconds",toc(t), ...
        "meanSamplingAttempts",mean([cases{stage}.samplingAttempt]));
end

%% 2. Per-reset cost: taskReset re-checks the witness route at 0.01 rad resolution
c3 = cases{3};
resetTimes = zeros(1,numel(c3)); checks = zeros(1,numel(c3));
for k = 1:numel(c3)
    t = tic; taskReset(model,c3(k),cfg); resetTimes(k) = toc(t);
    checks(k) = sum(max(1,ceil(max(abs(diff(c3(k).witness,1,2))./cfg.maxIncrement,[],1))));
end
p.reset = struct("meanSeconds",mean(resetTimes),"maxSeconds",max(resetTimes), ...
    "meanRouteChecks",mean(checks),"secondsPerRouteCheck",sum(resetTimes)/sum(checks));

%% 3. Per-step pieces on states visited by the untrained exploration policy
env = makeWaypointEnv(model,cfg,@()c3(1));
rng(cfg.agentSeed,"twister"); agent = makeTD3(env,cfg);
explorer = getExplorationPolicy(agent); greedy = getGreedyPolicy(agent);
Q = zeros(7,0); A = zeros(7,0); steps = 0; tStep = 0;
for k = 1:5
    [obs,state] = taskReset(model,c3(k),cfg);
    done = false;
    while ~done
        a = getAction(explorer,{obs}); a = a{1};
        Q(:,end+1) = state.q; A(:,end+1) = a; %#ok<AGROW>
        t = tic; [obs,~,done,state] = taskStep(a,state,model,cfg); tStep = tStep+toc(t);
        steps = steps+1;
    end
end
n = min(400,size(Q,2)); idx = round(linspace(1,size(Q,2),n));
qs = Q(:,idx)+min(max(A(:,idx),-cfg.maxIncrement),cfg.maxIncrement);
p.step.samples = n;
p.step.fullTaskStepSeconds = tStep/steps;
p.step.clipSeconds = timeit_(@() min(max(A(:,1),-cfg.maxIncrement),cfg.maxIncrement),2000);
p.step.jointLimitSeconds = timeit_(@() any(~isfinite(qs(:,1)) | qs(:,1)<model.lower | qs(:,1)>model.upper),2000);
p.step.selfCollisionSeconds = loopTime(@(q) checkCollision(model.tree,[q; model.gripper], ...
    SkippedSelfCollisions=model.collisionSkips),qs);
p.step.fkSeconds = loopTime(@(q) pandaPose(model,q),qs);
p.step.observationSeconds = timeit_(@() taskObservation(state,cfg),2000);
o1 = {obs};
p.step.explorationActionSeconds = timeit_(@() getAction(explorer,o1),300);
p.step.greedyActionSeconds = timeit_(@() getAction(greedy,o1),300);
p.step.safetyShareOfTaskStep = (p.step.jointLimitSeconds+p.step.selfCollisionSeconds)/p.step.fullTaskStepSeconds;

%% 4. Inside train(): env time against learning and MATLAB's loop (stage-1 case, 2000 steps)
envTime = 0; resetTime = 0;
fenv = rlFunctionEnv(rlNumericSpec([20 1]), ...
    rlNumericSpec([7 1],LowerLimit=-cfg.maxIncrement,UpperLimit=cfg.maxIncrement),@stepT,@resetT);
envTime = 0; resetTime = 0;
rng(cfg.agentSeed,"twister"); agent2 = makeTD3(fenv,cfg);
learnCalls = 0;
logger = rlDataLogger(); logger.LoggingOptions.LoggingDirectory = fullfile(tempdir,"td3-profile-log");
logger.AgentLearnFinishedFcn = @countLearn;
opts = rlTrainingOptions(MaxEpisodes=1000,MaxStepsPerEpisode=cfg.maxSteps, ...
    StopTrainingCriteria="GlobalStepCount",StopTrainingValue=2000,Verbose=false,Plots="none", ...
    SimulationStorageType="none");
t = tic; stats = train(agent2,fenv,opts,Logger=logger); total = toc(t);
envSteps = sum(stats.EpisodeSteps);
actionTime = envSteps*p.step.explorationActionSeconds;
p.train = struct("envSteps",envSteps,"episodes",numel(stats.EpisodeSteps),"seconds",total, ...
    "stepsPerSecond",envSteps/total,"envStepSeconds",envTime,"envResetSeconds",resetTime, ...
    "actionSecondsEstimate",actionTime,"learnCalls",learnCalls, ...
    "learnAndLoopSeconds",total-envTime-resetTime-actionTime);
p.train.secondsPerLearnCall = p.train.learnAndLoopSeconds/max(1,learnCalls);
p.machine = struct("matlab",version,"cores",feature("numcores"),"processor",getenv("PROCESSOR_IDENTIFIER"));
if outFile~=""
    writelines(jsonencode(p,PrettyPrint=true),outFile)
end

    function [o,s] = resetT
        t0 = tic; [o,s] = taskReset(model,cases{1}(1),cfg); resetTime = resetTime+toc(t0);
    end
    function [o,r,d,s] = stepT(a,s)
        t0 = tic; [o,r,d,s] = taskStep(a,s,model,cfg); envTime = envTime+toc(t0);
    end
    function out = countLearn(~)
        learnCalls = learnCalls+1; out = [];
    end
end

function t = medianTime(f,n)
x = zeros(1,n);
for k = 1:n, s = tic; f(); x(k) = toc(s); end
t = median(x);
end

function t = loopTime(f,qs)
s = tic;
for k = 1:size(qs,2), f(qs(:,k)); end
t = toc(s)/size(qs,2);
end
