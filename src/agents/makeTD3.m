function agent = makeTD3(env,cfg,model)
% Create TD3 with the shared networks and learner settings.

%% Build the shared networks, then add only TD3's own noise and delay settings
init = rlAgentInitializationOptions(NumHiddenUnit=cfg.hiddenUnits);
base = rlTD3Agent(getObservationInfo(env),getActionInfo(env),init);
scaling = observationScaling(model,cfg);
actor = shapeNetwork(getActor(base),scaling);
critics = getCritic(base);
for k = 1:numel(critics)
    critics(k) = shapeNetwork(critics(k),scaling);
end
options = sharedAgentOptions(base.AgentOptions,cfg);
options.PolicyUpdateFrequency = cfg.td3.policyDelay;
options.TargetUpdateFrequency = cfg.td3.policyDelay;
% Noise is in normalized action units: 0.1 is 0.001 rad per step.
options.ExplorationModel.StandardDeviationMin = min(cfg.td3.noiseMin,cfg.td3.noise);
options.ExplorationModel.StandardDeviation = cfg.td3.noise;
options.ExplorationModel.StandardDeviationDecayRate = cfg.td3.noiseDecay;
options.TargetPolicySmoothModel.StandardDeviationMin = cfg.td3.targetNoise;
options.TargetPolicySmoothModel.StandardDeviation = cfg.td3.targetNoise;
options.TargetPolicySmoothModel.LowerLimit = -cfg.td3.targetNoiseLimit;
options.TargetPolicySmoothModel.UpperLimit = cfg.td3.targetNoiseLimit;
% A new agent makes the target networks copies of the edited networks.
agent = rlTD3Agent(actor,critics,options);
end
