function [obs,reward,done,state] = taskStep(action,state,model,cfg)
assert(state.reason=="","Reset a terminated episode before stepping")
validateattributes(action,{'numeric'},{'real','finite','vector','numel',7})
delta = min(max(action(:),-cfg.maxIncrement),cfg.maxIncrement);
candidate = state.q + delta;
reason = pandaSafety(model,candidate);
target = state.targets(:,state.active);
before = norm(target-state.position);
state.steps = state.steps+1;
w = cfg.reward;
reward = -w.stepCost-w.actionChange*sum(((delta-state.previous)./cfg.maxIncrement).^2);
state.clipped = delta;
state.error = before;
if reason ~= ""
    state.previous = zeros(7,1);
    reward = reward-w.failure;
else
    state.previous = delta;
    state.q = candidate;
    state.position = pandaPose(model,candidate);
    state.error = norm(target-state.position);
    reward = reward+w.progressPerMetre*(before-state.error);
    if state.error <= cfg.positionTolerance
        state.dwell = state.dwell+1;
        reward = reward+w.hold;
        if state.dwell == cfg.holdSteps
            state.active = state.active+1;
            state.dwell = 0;
            reward = reward+w.waypoint;
            if state.active == 5
                reason = "success";
                reward = reward+w.success;
            end
        end
    else
        state.dwell = 0;
    end
    if reason=="" && state.steps>=cfg.maxSteps
        reason = "timeout";
        reward = reward-w.timeout;
    end
end
state.reason = reason;
done = reason ~= "";
obs = taskObservation(state,cfg);
end
