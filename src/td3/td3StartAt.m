function [obs,state] = td3StartAt(state,caseData,k,model,cfg)
% A shorter training episode (run 4): start a fresh taskReset state at waypoint k of the same case,
% from caseData.witness(:,k), the case's own pose at target k-1. taskReset already checked the whole
% witness route safe; the pose is checked again here. Counters stay at zero, so Waypoints counts only
% the waypoints reached in this episode and the full 400-step timeout still applies.
assert(any(k==2:4),"td3:start","Start waypoint must be 2, 3 or 4")
q = caseData.witness(:,k);
assert(pandaSafety(model,q)=="","td3:start","Unsafe start pose for case %s at waypoint %d",caseData.id,k)
state.q = q; state.candidate = q;
state.position = pandaPose(model,q);
state.active = k;
state.error = norm(state.targets(:,k)-state.position);
obs = taskObservation(state,cfg);
end
