function [candidate,actual] = sacCampaignBlock(candidate,cfg,model,cases,seed,budget,folder,targetedStarts,transform)
% Train one bounded block. All rollouts use the same shared transition.
if nargin<8
    targetedStarts = [];
end
if nargin<9
    transform = @(obs) obs;
else
    assert(cfg.curriculumWaypoints==4,"Use modified observations only in four-waypoint training.")
end
counting = false;
actual = 0;
finished = 0;
caseData = cases(1);
direction = "";
resetSeed = 0;
startError = NaN;
initialStep = 0;
initialWaypoint = 1;
stepsByStart = zeros(1,4);
errors = zeros(cfg.maxSteps,1);
holdEvents = false(cfg.maxSteps,1);
rows = cell(budget,1);
useHindsight = cfg.curriculumWaypoints==1 && candidate.replay~="uniform";
if useHindsight
    blank = struct("Observation",{{}},"Action",{{}},"Reward",0,"NextObservation",{{}},"IsDone",false);
    recorded = repmat(blank,budget,1);
else
    recorded = [];
end
stream = RandStream("mt19937ar",Seed=seed);
if cfg.curriculumWaypoints==1
    draws = randi(stream,2^31-1,1,candidate.resetCursor+budget+1);
else
    draws = randi(stream,numel(cases),1,candidate.resetCursor+budget+1);
end
env = makeWaypointEnv(model,cfg,@nextCase,@advance,ones(7,1),@resetEpisode);
if isempty(candidate.agent)
    rng(cfg.agentSeed,"twister")
    candidate.agent = makeSAC(env,cfg,true,sacObservationScaling(model,cfg),0.04,true);
    options = candidate.agent.AgentOptions;
    options.ExperienceBufferLength = 80000;
    options.LearningFrequency = 4;
    options.MaxMiniBatchPerEpoch = 4;
    keep = options.InfoToSave;
    keys = fieldnames(keep);
    for k = 1:numel(keys)
        keep.(keys{k}) = true;
    end
    options.InfoToSave = keep;
    candidate.agent.AgentOptions = options;
    if candidate.replay=="prioritized-her"
        candidate.agent.ExperienceBuffer = rlPrioritizedReplayMemory( ...
            getObservationInfo(env),getActionInfo(env),80000);
    else
        candidate.agent.ExperienceBuffer = rlReplayMemory( ...
            getObservationInfo(env),getActionInfo(env),80000);
    end
    assert(candidate.agent.ExperienceBuffer.Length==0 && candidate.agent.ExperienceBuffer.MaxLength==80000)
end
obs = reset(env);
greedy = getGreedyPolicy(candidate.agent);
action = getAction(greedy,{obs});
[nextObs,~,~,probe] = step(env,action{1});
policy = frozenController(candidate.agent,cfg.maxIncrement);
gap = max(abs(double(probe.requested)-double(policy(obs,[]))));
assert(max(abs(double(probe.requested)-double(cfg.maxIncrement.*action{1})))<1e-12)
assert(isequal(nextObs,transform(taskObservation(probe,cfg))))
if gap>=1e-8
    writetable(table(actual,gap),fullfile(folder,"interrupted-steps.csv"));
    error("Frozen action differed from the training environment by %.9g rad.",gap)
end
if isempty(candidate.randomState)
    rng(seed,"twister")
else
    rng(candidate.randomState)
end
options = rlTrainingOptions(MaxEpisodes=budget,MaxStepsPerEpisode=cfg.maxSteps, ...
    StopTrainingCriteria="GlobalStepCount",StopTrainingValue=budget, ...
    Plots="none",Verbose=false,SimulationStorageType="none");
counting = true;
timer = tic;
try
    stats = train(candidate.agent,env,options);
catch failure
    writetable(table(actual),fullfile(folder,"interrupted-steps.csv"));
    rethrow(failure)
end
wall = toc(timer);
counting = false;
% Write the actual count before any replay work or evaluation can fail.
writetable(table(actual,wall),fullfile(folder,"actual-steps.csv"));
assert(actual==budget && sum(stats.EpisodeSteps)==actual && numel(stats.EpisodeSteps)==finished)
assert(abs(double(getEntropyWeight(candidate.agent))-0.04)<1e-7)
writetable(vertcat(rows{1:finished}),fullfile(folder,"training-episodes.csv"));
candidate.randomState = rng;
if useHindsight
    candidate = appendHindsight(candidate,recorded,model,cfg,folder);
end

    function selected = nextCase
        if ~counting
            selected = cases(1);
            return
        end
        candidate.resetCursor = candidate.resetCursor+1;
        resetSeed = draws(candidate.resetCursor);
        if cfg.curriculumWaypoints==1
            [caseData,direction] = sampleStageOneReset(model,cfg,resetSeed,candidate.resetCursor);
        else
            caseData = cases(resetSeed);
        end
        startError = norm(caseData.targets(:,1)-pandaPose(model,caseData.q0));
        selected = caseData;
    end

    function [observation,state] = resetEpisode
        selected = nextCase();
        targetColumn = 0;
        if counting && ismatrix(targetedStarts) && size(targetedStarts,2)==2
            % Allocate half the steps to full routes and split the rest across 3 and 4.
            if sum(stepsByStart(3:4))<stepsByStart(1)
                [~,targetColumn] = min(stepsByStart(3:4));
            end
        elseif counting && ~isempty(targetedStarts) && mod(candidate.resetCursor,2)==0
            targetColumn = 1;
        end
        if targetColumn>0
            state = targetedStarts(resetSeed,targetColumn);
            observation = taskObservation(state,cfg);
            startError = state.error;
        else
            [observation,state] = taskReset(model,selected,cfg);
        end
        initialStep = state.steps;
        initialWaypoint = state.active;
        observation = transform(observation);
    end

    function [obs,reward,done,s] = advance(action,s)
        if counting && useHindsight
            before = taskObservation(s,cfg);
        end
        [obs,reward,done,s] = taskStep(cfg.maxIncrement.*action(:),s,model,cfg);
        obs = transform(obs);
        if ~counting
            return
        end
        actual = actual+1;
        stepsByStart(initialWaypoint) = stepsByStart(initialWaypoint)+1;
        errors(s.steps) = s.error;
        holdEvents(s.steps) = s.holdEvent;
        if useHindsight
            recorded(actual) = struct("Observation",{{before}},"Action",{{action(:)}}, ...
                "Reward",reward,"NextObservation",{{obs}},"IsDone",done);
        end
        if ~done && actual==budget
            done = true;
            s.reason = "checkpoint_cutoff";
        end
        if done
            finished = finished+1;
            rows{finished} = table(s.caseId,resetSeed,direction,startError,s.steps-initialStep, ...
                s.completed,s.reason,initialWaypoint,s.completed-initialWaypoint+1,initialStep, ...
                VariableNames=["CaseId","ResetDraw","Direction","StartErrorM","Steps","Waypoints", ...
                "Termination","InitialWaypoint","HoldsEarned","InitialElapsedSteps"]);
            if cfg.curriculumWaypoints==1
                progress = oneWaypointProgress(errors(1:s.steps),holdEvents(1:s.steps), ...
                    s.reason=="success",cfg.positionTolerance);
                rows{finished} = [rows{finished},progress];
            end
        end
    end
end

function candidate = appendHindsight(candidate,recorded,model,cfg,folder)
[extra,coverage] = oneWaypointHindsight(recorded,model,cfg);
directions = ["+X","-X","+Y","-Y"];
ends = cumsum(coverage.Transitions);
selected = false(height(coverage),1);
while nnz(selected)<floor(height(coverage)/3)
    selectable = arrayfun(@(d) any(coverage.Direction==d & ~selected),directions);
    counts = candidate.relabeledByDirection;
    counts(~selectable) = Inf;
    [~,group] = min(counts);
    k = find(coverage.Direction==directions(group) & ~selected,1);
    n = coverage.Transitions(k);
    episode = extra(ends(k)-n+1:ends(k));
    original = recorded(coverage.OriginalStartIndex(k)+(0:n-1));
    validateHindsightEpisode(episode,original,model,cfg,cfg.maxIncrement);
    append(candidate.agent.ExperienceBuffer,episode);
    selected(k) = true;
    candidate.relabeledByDirection(group) = candidate.relabeledByDirection(group)+1;
end
coverage.Inserted = selected;
writetable(coverage,fullfile(folder,"hindsight.csv"));
end
