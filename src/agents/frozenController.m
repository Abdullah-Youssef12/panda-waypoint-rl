function controller = frozenController(agent)
policy = getGreedyPolicy(agent);
controller = @(obs,~) action(policy,obs);
end

function delta = action(policy,obs)
value = getAction(policy,{obs});
delta = value{1};
end
