function [caseData, direction] = sampleStageOneReset(model,cfg,resetSeed,resetIndex)
% Draw one new collision-checked start and target rather than reuse a route bank.
assert(cfg.curriculumWaypoints==1 && cfg.stageOneTrainingRange(1)>cfg.positionTolerance)
axes = [1 -1 0 0; 0 0 1 -1; 0 0 0 0];
names = ["+X","-X","+Y","-Y"];
group = mod(resetIndex-1,numel(names))+1;
caseData = sampleCases(model,cfg,resetSeed,1,2,axes(:,group),cfg.stageOneTrainingRange);
caseData.id = compose("stage1-train-%06d",resetIndex);
direction = names(group);
end
