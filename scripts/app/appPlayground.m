function result = appPlayground(controller,points,cfg)
% Waypoints tab: one controller drives the arm through points the user placed.
% Nothing else moves the robot. Every step goes through the shared taskStep (clip, joint-limit and
% self-collision check), exactly as in evaluation.
% controller: @(obs,state) returning a 7x1 increment in rad. points: 3xN, N = 1..12 (m).
% The task holds four waypoints, so longer lists run as groups of four, each with the task's own
% 20 s limit; the arm and its last move carry over from one group to the next. A short last group
% repeats its last point.
arguments
    controller (1,1) function_handle
    points (3,:) double
    cfg (1,1) struct = projectConfig
end
n = size(points,2); maxPoints = 12;
assert(n>=1 && n<=maxPoints,"app:playground","Place 1 to %d waypoints.",maxPoints)
assert(all(points>=cfg.workspaceMin & points<=cfg.workspaceMax,'all'),"app:playground", ...
    "Waypoints must be inside the task box.")
model = pandaModel(cfg);
groups = ceil(n/4); q = zeros(7,groups*cfg.maxSteps+1); xyz = zeros(3,groups*cfg.maxSteps+1);
k = 0; reached = 0; reason = "success"; qNow = cfg.startCenter; previous = zeros(7,1);
for g = 1:groups
    index = (g-1)*4+1:min(4*g,n);
    state = playgroundReset(model,qNow,points(:,index([1:end repmat(end,1,4-numel(index))])));
    state.previous = previous; obs = taskObservation(state,cfg);
    if g==1, q(:,1) = state.q; xyz(:,1) = state.position; end
    done = false; j = 0;
    while ~done && j<cfg.maxSteps
        j = j+1; k = k+1;
        [obs,~,done,state] = taskStep(controller(obs,state),state,model,cfg);
        q(:,k+1) = state.q; xyz(:,k+1) = state.position;
    end
    reached = reached+min(state.completed,numel(index));
    qNow = state.q; previous = state.previous;
    reason = string(state.reason); if reason=="", reason = "timeout"; end
    if reason~="success", break; end % timeout, joint_limit or self_collision (shared taskStep)
end
result = struct("q",q(:,1:k+1),"position",xyz(:,1:k+1),"targets",points,"placed",n, ...
    "reached",reached,"success",reached==n,"groups",groups, ...
    "reason",reason,"steps",k,"seconds",k*cfg.dt,"finalErrorM",state.error,"dt",cfg.dt);
end

function state = playgroundReset(model,q0,targets)
% Same task memory as the shared taskReset section 3; taskReset itself needs a joint-space witness
% route, which hand-placed points do not have. checkApp keeps the fields in step.
position = pandaPose(model,q0);
state = struct("q",q0,"position",position, ...
    "targets",targets,"active",1,"dwell",0,"steps",0,"completed",0, ...
    "previous",zeros(7,1),"requested",zeros(7,1),"clipped",zeros(7,1), ...
    "candidate",q0,"holdEvent",0,"waypointEvent",0,"successEvent",0, ...
    "timeoutEvent",0,"reason","","error",norm(targets(:,1)-position), ...
    "caseId","waypoints-tab");
end
