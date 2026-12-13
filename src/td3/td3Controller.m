function controller = td3Controller(agent,v,cfg)
% Greedy (no exploration) TD3 controller for evaluateCases under variant v (td3Variant): the agent sees
% td3Observe(obs) and its action is returned in rad. With v off it is the shared frozenController.
if isequal(v,td3Variant())
    controller = frozenController(agent);
    return
end
policy = getGreedyPolicy(agent);
unit = 1;
if v.actionScale, unit = cfg.maxIncrement(:); end
controller = @(obs,state) td3FilterAction(unit.*act(policy,td3Observe(obs,v)), ...
    state.previous,v.actionFilter);
end

function a = act(policy,obs)
value = getAction(policy,{obs});
a = double(value{1});
end
