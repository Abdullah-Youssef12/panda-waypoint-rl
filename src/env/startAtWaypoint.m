function [obs,state] = startAtWaypoint(model,caseData,cfg,first,elapsed,checkRoute)
% Start a shorter training episode at waypoint FIRST of a validated route.
% Success still means finishing waypoint 4, so every stage keeps the same task rules.
% ELAPSED steps are charged to the clock, as if the earlier waypoints had been visited.
% The completed counter stays at zero and counts only holds earned in this episode.

if nargin<6
    checkRoute = true;
end

%% 1. Validate the full route with the shared reset
[obs,state] = taskReset(model,caseData,cfg,checkRoute);
validateattributes(first,{'numeric'},{'scalar','integer','>=',1,'<=',4})
validateattributes(elapsed,{'numeric'},{'scalar','integer','>=',0,'<',cfg.maxSteps})
if first==1 && elapsed==0
    return
end

%% 2. Move to the safe pose that reached the previous waypoint
q = caseData.witness(:,first);
assert(pandaSafety(model,q)=="","Unsafe start pose at waypoint %d",first)
remaining = 0;
for j = first:4
    travel = max(abs(caseData.witness(:,j+1)-caseData.witness(:,j))./cfg.maxIncrement);
    remaining = remaining+ceil(travel)+cfg.holdSteps;
end
assert(elapsed+remaining<=cfg.maxSteps,"Too little time left for this start")
state.q = q;
state.candidate = q;
state.position = pandaPose(model,q);
state.active = first;
state.steps = elapsed;
state.error = norm(state.targets(:,first)-state.position);
obs = taskObservation(state,cfg);
end
