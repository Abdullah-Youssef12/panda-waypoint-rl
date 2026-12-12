function info = td3_inspect(outFile)
% Build the TD3 agent exactly as the shared runner does and report its real options.
% Writes JSON when outFile is given. Does not train.
arguments
    outFile (1,1) string = ""
end
cfg = projectConfig;
model = pandaModel(cfg);
cases = sampleCases(model,cfg,cfg.trainSeeds(1),1,1);
env = makeWaypointEnv(model,cfg,@()cases(1));
prior = rng; restore = onCleanup(@()rng(prior));
rng(cfg.agentSeed,"twister")
agent = makeTD3(env,cfg);
o = agent.AgentOptions;
info = struct();
info.matlab = version;
info.agentClass = class(agent);
info.isHandle = isa(agent,"handle");
info.options = td3OptionStruct(o);
actor = getActor(agent);
critics = getCritic(agent);
info.actor = describeApprox(actor);
info.critics = arrayfun(@describeApprox,critics);
ai = getActionInfo(env);
info.actionLower = ai.LowerLimit(:).';
info.actionUpper = ai.UpperLimit(:).';
% Greedy actor outputs on a spread of real observations to see scale vs +/-0.01 rad.
[obs,state] = taskReset(model,cases(1),cfg);
policy = getGreedyPolicy(agent);
outs = zeros(7,50);
for k = 1:50
    a = getAction(policy,{obs});
    outs(:,k) = a{1};
    [obs,~,done,state] = taskStep(outs(:,k),state,model,cfg);
    if done, break, end
end
outs = outs(:,1:k);
info.greedyUntrained = struct("steps",k,"maxAbsRad",max(abs(outs),[],"all"), ...
    "meanAbsRad",mean(abs(outs),"all"),"fractionAtBound",mean(abs(outs)>=0.0099,"all"));
% Exploration (noisy) actions: getAction(agent) is greedy in R2026a, so use the exploration policy.
rng(1,"twister")
explorer = getExplorationPolicy(agent);
[obs,state] = taskReset(model,cases(1),cfg);
noisy = zeros(7,50);
for k = 1:50
    a = getAction(explorer,{obs});
    noisy(:,k) = a{1};
    [obs,~,done,state] = taskStep(noisy(:,k),state,model,cfg);
    if done, break, end
end
noisy = noisy(:,1:k);
info.exploratoryUntrained = struct("steps",k,"maxAbsRad",max(abs(noisy),[],"all"), ...
    "meanAbsRad",mean(abs(noisy),"all"),"fractionAtBound",mean(abs(noisy)>=0.0099,"all"));
if outFile~=""
    fid = fopen(outFile,"w","n","UTF-8"); c = onCleanup(@()fclose(fid));
    fprintf(fid,"%s\n",jsonencode(info,PrettyPrint=true));
end
end


function d = describeApprox(a)
% Class, learnable count and layer list of an actor or critic (restored from 190c98a).
net = getModel(a);
layers = strings(0,1);
try
    L = net.Layers;
    layers = string(arrayfun(@(x) string(class(x))+":"+string(x.Name),L));
catch
end
d = struct("class",class(a),"learnables",sum(cellfun(@numel,getLearnableParameters(a))), ...
    "layers",strjoin(layers,"; "));
end
