function obs = td3Observe(obs,v)
% The observation the TD3 agent sees under variant v (td3Variant): the time-remaining input (13) is
% clamped at >= v.timeFloor, and with v.hideIndex the waypoint number (11) always reads 1.
% The same function runs in training, evaluation and the probe.
if v.timeFloor>0
    obs(13) = max(obs(13),v.timeFloor);
end
if v.hideIndex
    obs(11) = 1;
end
end
