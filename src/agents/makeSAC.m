function agent = makeSAC(env,cfg)
init = rlAgentInitializationOptions(NumHiddenUnit=cfg.hiddenUnits);
agent = rlSACAgent(getObservationInfo(env),getActionInfo(env),init);
agent.AgentOptions.ResetExperienceBufferBeforeTraining = false;
end
