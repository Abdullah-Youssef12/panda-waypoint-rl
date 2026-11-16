function obs = taskObservation(state,cfg)
active = zeros(4,1);
if state.active <= 4
    active(state.active) = 1;
end
offsets = state.targets - state.position;
obs = [state.q; offsets(:); active; state.dwell/cfg.holdSteps; ...
    state.previous; max(0,1-state.steps/cfg.maxSteps)];
end
