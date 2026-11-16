function agent = makeTD3(env,cfg)
init = rlAgentInitializationOptions(NumHiddenUnit=cfg.hiddenUnits);
agent = rlTD3Agent(getObservationInfo(env),getActionInfo(env),init);
agent.AgentOptions.ResetExperienceBufferBeforeTraining = false;
end
