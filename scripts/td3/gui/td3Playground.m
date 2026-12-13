function result = td3Playground(source,points,cfg)
% Waypoints tab: the run's own greedy TD3 agent drives the arm through points the user placed.
% Nothing else moves the robot: no IK, no planner, no witness route. Every step goes through the
% shared taskStep (clip, joint-limit and self-collision check), exactly as in evaluation.
% source: a run folder (its policy.mat) or a checkpoint folder. points: 3xN, N = 1..4 (m).
% Fewer than four points repeat the last one, because the task always has four waypoints.
arguments
    source (1,1) string
    points (3,:) double
    cfg (1,1) struct = projectConfig
end
n = size(points,2);
assert(n>=1 && n<=4,"td3:playground","Place 1 to 4 waypoints.")
assert(all(points>=cfg.workspaceMin & points<=cfg.workspaceMax,'all'),"td3:playground", ...
    "Waypoints must be inside the task box.")
if isfile(fullfile(source,"policy.mat"))
    agent = load(fullfile(source,"policy.mat")).agent; runDir = source;
else
    [agent,~,folder] = td3LoadCheckpoint(source); runDir = fileparts(fileparts(folder));
end
run = jsondecode(fileread(fullfile(runDir,"run.json")));
variant = struct();
if isfield(run,"spec") && isfield(run.spec,"variant") && isstruct(run.spec.variant), variant = run.spec.variant; end
if isfield(run,"rewardOverrides")
    for key = string(fieldnames(run.rewardOverrides)).', cfg.reward.(key) = run.rewardOverrides.(key); end
end
controller = td3Controller(agent,td3Variant(variant),cfg);
model = pandaModel(cfg);
targets = points(:,[1:n repmat(n,1,4-n)]);
state = playgroundReset(model,cfg.startCenter,targets);
obs = taskObservation(state,cfg);
q = zeros(7,cfg.maxSteps+1); xyz = zeros(3,cfg.maxSteps+1); done = false; k = 0;
q(:,1) = state.q; xyz(:,1) = state.position;
while ~done && k<cfg.maxSteps
    k = k+1;
    [obs,~,done,state] = taskStep(controller(obs,state),state,model,cfg);
    q(:,k+1) = state.q; xyz(:,k+1) = state.position;
end
reached = min(state.completed,n);
reason = string(state.reason); if reason=="", reason = "timeout"; end
result = struct("q",q(:,1:k+1),"position",xyz(:,1:k+1),"targets",targets,"placed",n, ...
    "reached",reached,"success",reached==n, ...
    "reason",reason,"steps",k,"seconds",k*cfg.dt,"finalErrorM",state.error,"dt",cfg.dt);
end

function state = playgroundReset(model,q0,targets)
% Same task memory as the shared taskReset section 3; taskReset itself needs a joint-space witness
% route, which hand-placed points do not have. td3_waypoints_selfcheck keeps the fields in step.
position = pandaPose(model,q0);
state = struct("q",q0,"position",position, ...
    "targets",targets,"active",1,"dwell",0,"steps",0,"completed",0, ...
    "previous",zeros(7,1),"requested",zeros(7,1),"clipped",zeros(7,1), ...
    "candidate",q0,"holdEvent",0,"waypointEvent",0,"successEvent",0, ...
    "timeoutEvent",0,"reason","","error",norm(targets(:,1)-position), ...
    "caseId","waypoints-tab");
end
