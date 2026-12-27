% Include previous action and dwell so the observation contains reward/task memory.
function obs = taskObservation(state,cfg)
% Pack the joint pose and task memory into the 20-value observation.

%% Pack the task state
% q(1:7), target error(8:10), index(11), dwell fraction(12),
% remaining-time fraction(13), previous applied increment(14:20).
% The shown time never falls below clockFloor, so a late waypoint looks like an early one.
% The timeout and its penalty still use the true step count in taskStep.
obs = [state.q; state.targets(:,state.active)-state.position; state.active; ...
    state.dwell/cfg.holdSteps; max(cfg.clockFloor,1-state.steps/cfg.maxSteps); state.previous];
end
