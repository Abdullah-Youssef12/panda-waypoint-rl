cd('D:/University/Selected Topics in Robotics and AI MCT464/Reinforcement Learning Project/panda-waypoint-rl'); startup;
cfg = projectConfig; model = pandaModel(cfg); cases = sampleCases(model,cfg,cfg.trainSeeds(1),1,1);
env = makeWaypointEnv(model,cfg,@()cases(1));
rng(cfg.agentSeed,"twister"); fresh = makeSAC(env,cfg);
b = load('output/sac-smoke-20261212-001918-918/policy.mat').agent;
w1 = td3Weights(fresh); w2 = td3Weights(b);
fprintf("SACFRESH equal=%d maxgap=%.3g n=%d\n",isequal(w1,w2),max(abs(w1-w2)),numel(w1));
