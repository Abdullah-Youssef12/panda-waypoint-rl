% Share the same transition with scripts and Simulink so task rules cannot drift.
function env = makeWaypointEnv(model,cfg,nextCase,stepFcn,resetFcn)
% Connect the shared reset and step functions to MATLAB RL.
% Agents act in [-1,1]; the wrapper multiplies once by the joint limit in radians.
arguments
    model
    cfg
    nextCase
    stepFcn = @(a,s)taskStep(cfg.maxIncrement.*double(a(:)),s,model,cfg)
    resetFcn = @()taskReset(model,nextCase(),cfg)
end

%% Declare the observation and bounded increment action
obs = rlNumericSpec([20 1],Name="panda_waypoint_observation");
act = rlNumericSpec([7 1],LowerLimit=-1,UpperLimit=1,Name="normalized_joint_increment");
env = rlFunctionEnv(obs,act,stepFcn,resetFcn);
end
