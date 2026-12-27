function penalty = limitPenalty(q,model,cfg)
% Soft cost for sitting close to a joint limit, shared by both agents.
% Each joint within cfg.reward.limitMargin rad of a limit costs limit*(1-d/margin)^2,
% where d is the distance to the nearer limit. The formula comes from TD3 run 5.
% It is a preference for central postures, not policy-invariant reward shaping.
w = cfg.reward;
distance = min(q-model.lower,model.upper-q);
penalty = w.limit*sum(max(0,1-max(distance,0)/w.limitMargin).^2);
end
