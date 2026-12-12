W = "D:/University/Selected Topics in Robotics and AI MCT464/Reinforcement Learning Project/panda-waypoint-rl";
cd(W); startup
cfg = projectConfig; model = pandaModel(cfg); env = makeWaypointEnv(model,cfg,@() sampleCases(model,cfg,31,1,1)); rng(cfg.agentSeed);
fresh = makeTD3(env,cfg);
fprintf("fresh actor %.3f critic %.3f\n",wn(getActor(fresh)),wn(getCritic(fresh)));
r = "td3-dev-20261212-043248-131";
ids = ["ckpt-0010036","ckpt-0020036","ckpt-0030036","ckpt-0040036","ckpt-0050036","ckpt-0060000","ckpt-0300000"];
for id = ids
    agent = load(fullfile(W,"output",r,"checkpoints",id,"agent.mat"),"agent").agent;
    a = getActor(agent); c = getCritic(agent);
    p = getLearnableParameters(a);
    fprintf("%s actor %.4f (max|w| %.2e, layers %s) critic %.3f\n",id,wn(a),max(cellfun(@(x) max(abs(double(x)),[],"all"),p)), ...
        strjoin(string(cellfun(@(x) sprintf("%.3f",norm(double(x(:)))),p,"UniformOutput",false)),"/"),wn(c));
end
disp(agent.AgentOptions.CriticOptimizerOptions(1).L2RegularizationFactor)
function n = wn(x)
n = 0;
for k = 1:numel(x)
    p = getLearnableParameters(x(k));
    n = n + sum(cellfun(@(v) sum(double(v).^2,"all"),p));
end
n = sqrt(n);
end
