function controller = frozenController(source,cfg)
% Use a trained policy without exploration. SOURCE is an agent or a saved greedy policy.
% The policy acts in [-1,1]; multiply once by the joint limit to get radians.
if isa(source,"rl.agent.AbstractAgent")
    source = getGreedyPolicy(source);
end
controller = @(obs,~) cfg.maxIncrement.*unitAction(source,obs);
end

function value = unitAction(policy,obs)
value = getAction(policy,{obs});
value = double(value{1});
end
