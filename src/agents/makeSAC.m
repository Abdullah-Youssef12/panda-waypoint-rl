function agent = makeSAC(env,cfg,model)
% Create SAC with the shared networks and learner settings.

%% Build the shared networks, then add only SAC's own entropy settings
init = rlAgentInitializationOptions(NumHiddenUnit=cfg.hiddenUnits);
base = rlSACAgent(getObservationInfo(env),getActionInfo(env),init);
scaling = observationScaling(model,cfg);
actor = shapeNetwork(getActor(base),scaling);
critics = getCritic(base);
for k = 1:numel(critics)
    critics(k) = shapeNetwork(critics(k),scaling);
end
options = sharedAgentOptions(base.AgentOptions,cfg);
options.EntropyWeightOptions.EntropyWeight = cfg.sac.entropyWeight;
options.EntropyWeightOptions.TargetEntropy = cfg.sac.targetEntropy;
if cfg.sac.entropy=="fixed"
    % R2024b needs a live optimizer; this rate keeps the weight effectively constant.
    options.EntropyWeightOptions.LearnRate = 1e-12;
else
    options.EntropyWeightOptions.LearnRate = cfg.learner.learnRate;
end
% A new agent makes the target critics copies of the edited critics.
agent = rlSACAgent(actor,critics,options);
end
