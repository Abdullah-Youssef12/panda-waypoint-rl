function [row,trace] = rolloutCase(controller,model,cfg,caseData,first,elapsed)
% Run one episode and calculate its errors, return and action smoothness.

% first and elapsed start a shorter development episode; omit them for full routes.
if nargin<5
    first = 1;
    elapsed = 0;
end

%% 1. Reset and record every applied transition
[obs,state] = startAtWaypoint(model,caseData,cfg,first,elapsed);
decision = 0;
trace = zeros(cfg.maxSteps,49);
clockStart = tic;
for k = 1:cfg.maxSteps
    % Log the old target index because ErrorM and Reward refer to that target.
    active = state.active;
    % Time the controller alone: collision checking dominates the rest of the step.
    clock = tic;
    request = controller(obs,state);
    decision = decision+toc(clock);
    [obs,reward,done,state] = taskStep(request,state,model,cfg);
    trace(k,:) = [k, active, state.error, reward, double(done), state.dwell, ...
        state.previous.', state.q.', state.position.', state.requested.', ...
        state.clipped.', state.candidate.', state.holdEvent,state.waypointEvent, ...
        state.successEvent,state.timeoutEvent,state.completed];
    if done
        break
    end
end

%% 2. Calculate episode metrics from the trace
elapsedWall = toc(clockStart);
trace = array2table(trace(1:k,:),VariableNames=["Step","ActiveWaypoint","ErrorM", ...
    "Reward","Done","Dwell",compose("Increment%d",1:7),compose("Q%d",1:7),["X","Y","Z"], ...
    compose("Requested%d",1:7),compose("Clipped%d",1:7),compose("Candidate%d",1:7), ...
    "HoldEvent","WaypointEvent","SuccessEvent","TimeoutEvent","Completed"]);
increments = trace{:,7:13};
row = table(caseData.id,state.reason=="success",state.completed,state.reason, ...
    sum(trace.Reward),trace.ErrorM(end),mean(trace.ErrorM),max(trace.ErrorM), ...
    state.reason=="joint_limit",state.reason=="self_collision", ...
    mean(abs(increments),"all"),max(abs(increments),[],"all"), ...
    sum(diff([zeros(1,7);increments],1,1).^2,"all"),k*cfg.dt,elapsedWall,1000*decision/k, ...
    VariableNames=["CaseId","Success","Waypoints","Termination","Return","FinalErrorM", ...
    "MeanErrorM","MaxErrorM","JointLimit","Collision","MeanIncrementRad","MaxIncrementRad", ...
    "SquaredActionChangeRad2","SimulatedSeconds","WallSeconds","DecisionMs"]);
end
