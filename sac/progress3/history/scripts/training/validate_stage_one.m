function folder = validate_stage_one(progressWeight)
% Validate Stage 1 reset and hindsight replay contracts without training.
arguments
    progressWeight (1,1) double {mustBeMember(progressWeight,[20 60])} = 20
end
cfg = projectConfig;
cfg.reward.progressPerMetre = progressWeight;
cfg.curriculumWaypoints = 1;
cfg.maxSteps = 150;
cfg.segmentRange(2,:) = [0.024 0.052];
cfg.stageOneTrainingRange = [0.022 0.032];
model = pandaModel(cfg);
folder = makeRunFolder("sac-stage-one-validation");
stream = RandStream("mt19937ar",Seed=cfg.trainSeeds(1));
seeds = randi(stream,2^31-1,1,16);
resetRows = cell(numel(seeds),1);
targets = zeros(numel(seeds),3);
axes = [1 -1 0 0; 0 0 1 -1; 0 0 0 0];
index = 0;
c = struct();
direction = "";
env = makeWaypointEnv(model,cfg,@nextCase);
index = 0;
for k = 1:numel(seeds)
    obs = reset(env);
    offset = obs(8:10);
    distance = norm(offset);
    alignment = dot(offset,axes(:,mod(k-1,4)+1))/distance;
    assert(distance>=cfg.stageOneTrainingRange(1) && distance<=cfg.stageOneTrainingRange(2) && alignment>=0.5)
    assert(obs(11)==1 && obs(12)==0 && obs(13)==1 && all(obs(14:20)==0))
    [repeated,~] = sampleStageOneReset(model,cfg,seeds(k),k);
    assert(isequaln(c,repeated),"Seed and reset cursor did not reproduce the same case.")
    targets(k,:) = c.targets.';
    resetRows{k} = table(c.id,seeds(k),direction,distance,alignment, ...
        VariableNames=["CaseId","ResetSeed","Direction","StartErrorM","DirectionAlignment"]);
end
assert(size(unique(targets,"rows"),1)==numel(seeds))
writetable(vertcat(resetRows{:}),fullfile(folder,"resets.csv"));
previousGate = load(fullfile("output","sac-fresh-sequence-20261211-182834-925", ...
    "stage-1-cases.mat"),"gateCases","gateSeed");
gate = sampleCases(model,cfg,previousGate.gateSeed,12,2,repmat(axes,1,3));
assert(isequaln(gate,previousGate.gateCases),"The held-out promotion gate changed.")

% Reach, leave, then complete a hold. A reach does not earn a hold interval.
enter = oneWaypointProgress([0.03 0.019 0.021],[0 0 0],false,cfg.positionTolerance);
broken = oneWaypointProgress([0.03 0.019 0.018 0.017 0.021 0.019 0.018], ...
    [0 0 1 1 0 0 1],false,cfg.positionTolerance);
held = oneWaypointProgress([0.03 0.019 repmat(0.018,1,10)], ...
    [0 0 ones(1,10)],true,cfg.positionTolerance);
assert(enter.Reached && enter.FirstReachStep==2 && enter.LongestHoldSteps==0 && ~enter.HoldCompleted)
assert(broken.LongestHoldSteps==2 && ~broken.HoldCompleted)
assert(held.LongestHoldSteps==10 && held.HoldCompleted)
writetable([enter;broken;held],fullfile(folder,"progress-checks.csv"));

archive = fullfile("output","sac-fresh-sequence-20261211-182834-925","policy.mat");
saved = load(archive,"agent","metadata");
recorded = allExperiences(saved.agent.ExperienceBuffer);
[examples,coverage] = oneWaypointHindsight(recorded,model,cfg);
assert(~isempty(examples) && numel(unique(coverage.Direction))==4)
checkRows = cell(height(coverage),1);
cursor = 0;
for j = 1:height(coverage)
    count = coverage.Transitions(j);
    original = recorded(coverage.OriginalStartIndex(j)+(0:count-1));
    episode = examples(cursor+(1:count));
    [rewardGap,observationGap] = validateHindsightEpisode(episode,original,model,cfg,saved.metadata.actionScale);
    checkRows{j} = table(rewardGap,observationGap);
    cursor = cursor+count;
end
writetable([coverage,vertcat(checkRows{:})],fullfile(folder,"hindsight-validation.csv"));
% Confirm the validated experiences are accepted by MATLAB's actual replay API.
buffer = rlPrioritizedReplayMemory(getObservationInfo(saved.agent),getActionInfo(saved.agent),numel(examples));
append(buffer,examples);
assert(buffer.Length==numel(examples))
writeRunMetadata(folder,struct("trainingSteps",0,"progressPerMetre",progressWeight,"resetCases",numel(seeds), ...
    "validatedHindsightEpisodes",height(coverage),"validatedHindsightTransitions",numel(examples)));
fprintf("Validated %d resampled resets and %d hindsight episodes (%d transitions): %s\n", ...
    numel(seeds),height(coverage),numel(examples),folder)

    function selected = nextCase
        index = index+1;
        [c,direction] = sampleStageOneReset(model,cfg,seeds(index),index);
        selected = c;
    end
end
