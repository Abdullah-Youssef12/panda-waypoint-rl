% Share the same transition with scripts and Simulink so task rules cannot drift.
function env = makeWaypointEnv(model,cfg,nextCase)
% Connect the shared reset and step functions to MATLAB RL.

%% Declare the observation and bounded increment action
obs = rlNumericSpec([20 1],Name="panda_waypoint_observation");
act = rlNumericSpec([7 1],LowerLimit=-cfg.maxIncrement, ...
    UpperLimit=cfg.maxIncrement,Name="joint_increment_rad");
env = rlFunctionEnv(obs,act,@(a,s)taskStep(a,s,model,cfg), ...
    @()taskReset(model,nextCase(),cfg));
end
