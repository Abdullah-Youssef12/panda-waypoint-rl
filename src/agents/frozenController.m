function controller = frozenController(agent)
% Use a trained policy without exploration during a comparison.

%% Evaluate without exploration
% Greedy evaluation keeps training exploration out of the controller comparison.
policy = getGreedyPolicy(agent);
controller = @(obs,~) action(policy,obs);
end

function delta = action(policy,obs)
value = getAction(policy,{obs});
delta = value{1};
end
