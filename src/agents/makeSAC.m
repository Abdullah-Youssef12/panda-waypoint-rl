function agent = makeSAC(env,cfg)
% Create SAC with the shared observation, action and network sizes.

%% Create the agent
init = rlAgentInitializationOptions(NumHiddenUnit=cfg.hiddenUnits);
agent = rlSACAgent(getObservationInfo(env),getActionInfo(env),init);
% Keep experience across curriculum stages instead of restarting learning.
agent.AgentOptions.ResetExperienceBufferBeforeTraining = false;
end
