function [obs,state] = taskReset(model,caseData,cfg)
assert(pandaSafety(model,caseData.q0)=="","Invalid episode start")
state = struct("q",caseData.q0,"position",pandaPose(model,caseData.q0), ...
    "targets",caseData.targets,"active",1,"dwell",0,"steps",0, ...
    "previous",zeros(7,1),"clipped",zeros(7,1),"reason","","error",NaN,"caseId",caseData.id);
obs = taskObservation(state,cfg);
end
