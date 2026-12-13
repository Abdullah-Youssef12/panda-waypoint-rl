function controller = frozenController(agent,actionScale)
% Use a trained policy without exploration during a comparison.
arguments
    agent
    actionScale (7,1) double = ones(7,1)
end

%% Evaluate without exploration
% Greedy evaluation keeps training exploration out of the controller comparison.
policy = getGreedyPolicy(agent);
controller = @(obs,~) actionScale.*action(policy,obs);
end

function delta = action(policy,obs)
value = getAction(policy,{obs});
delta = value{1};
end
