function agent = makeTD3(env,cfg)
% Create TD3 with the same interface and hidden width as SAC.

%% Create the agent
init = rlAgentInitializationOptions(NumHiddenUnit=cfg.hiddenUnits);
agent = rlTD3Agent(getObservationInfo(env),getActionInfo(env),init);
% Use the same replay-buffer continuity as SAC for a matched comparison.
agent.AgentOptions.ResetExperienceBufferBeforeTraining = false;
end
