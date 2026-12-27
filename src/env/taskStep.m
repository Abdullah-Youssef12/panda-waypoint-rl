function [obs,reward,done,state] = taskStep(action,state,model,cfg)
% Apply one safe joint increment, then update dwell, reward and termination.

%% 1. Check and clip the requested movement
assert(state.reason=="","Reset a terminated episode before stepping")
validateattributes(action,{'numeric'},{'real','finite','vector','numel',7})
requested = action(:);
delta = min(max(requested,-cfg.maxIncrement),cfg.maxIncrement);
candidate = state.q + delta;
reason = pandaSafety(model,candidate);

%% 2. Keep the old target for the reward calculation
% Reward uses the target active at the start, even when this step completes it.
target = state.targets(:,state.active);
before = norm(target-state.position);
state.steps = state.steps+1;
state.requested = requested;
state.clipped = delta;
state.candidate = candidate;
state.error = before;
state.holdEvent = 0;
state.waypointEvent = 0;
state.successEvent = 0;
state.timeoutEvent = 0;
w = cfg.reward;

%% 3. Reject unsafe movement, or accept and score it
% Check the candidate before accepting it, so a failure cannot move the robot.
if reason ~= ""
    % No movement was applied; keep the old pose and give only the failure penalty.
    state.previous = zeros(7,1);
    reward = -w.failure;
else
    movementChange = sum((delta-state.previous).^2);
    state.previous = delta;
    state.q = candidate;
    state.position = pandaPose(model,candidate);
    state.error = norm(target-state.position);

    %% 4. Count complete intervals inside the tolerance
    % Arrival alone earns no dwell: both ends of the interval must be inside.
    if before <= cfg.positionTolerance && state.error <= cfg.positionTolerance
        state.dwell = state.dwell+1;
        state.holdEvent = 1;
        if state.dwell == cfg.holdSteps
            state.completed = state.completed+1;
            state.waypointEvent = 1;
            if state.active == 4
                % Keep active=4 and dwell=10 so the terminal observation stays valid.
                reason = "success";
                state.successEvent = 1;
            else
                state.active = state.active+1;
                state.dwell = 0;
            end
        end
    else
        state.dwell = 0;
    end

    %% 5. Give final success priority over the time limit
    if reason=="" && state.steps>=cfg.maxSteps
        reason = "timeout";
        state.timeoutEvent = 1;
    end
    % Use raw squared changes in applied increments, as in the report.
    reward = w.progressPerMetre*(before-state.error)+w.hold*state.holdEvent ...
        +w.waypoint*state.waypointEvent+w.success*state.successEvent ...
        -w.actionChange*movementChange-w.stepCost-w.timeout*state.timeoutEvent ...
        -limitPenalty(state.q,model,cfg);
end

%% 6. Return the next observation and terminal flag
state.reason = reason;
done = reason ~= "";
obs = taskObservation(state,cfg);
end
