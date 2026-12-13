% Share the same transition with scripts and Simulink so task rules cannot drift.
function env = makeWaypointEnv(model,cfg,nextCase,stepFcn,actionLimit,resetFcn)
% Connect the shared reset and step functions to MATLAB RL.
if nargin<4
    stepFcn = @(a,s)taskStep(a,s,model,cfg);
end
actionName = "joint_increment_rad";
if nargin<5
    actionLimit = cfg.maxIncrement;
elseif ~isequal(actionLimit,cfg.maxIncrement)
    actionName = "normalized_joint_increment";
end
if nargin<6
    resetFcn = @()taskReset(model,nextCase(),cfg);
end

%% Declare the observation and bounded increment action
obs = rlNumericSpec([20 1],Name="panda_waypoint_observation");
act = rlNumericSpec([7 1],LowerLimit=-actionLimit, ...
    UpperLimit=actionLimit,Name=actionName);
env = rlFunctionEnv(obs,act,stepFcn,resetFcn);
end
