function env = makeWaypointEnv(model,cfg,nextCase)
obs = rlNumericSpec([32 1],Name="panda_waypoint_observation");
act = rlNumericSpec([7 1],LowerLimit=-cfg.maxIncrement, ...
    UpperLimit=cfg.maxIncrement,Name="joint_increment_rad");
env = rlFunctionEnv(obs,act,@(a,s)taskStep(a,s,model,cfg), ...
    @()taskReset(model,nextCase(),cfg));
end
