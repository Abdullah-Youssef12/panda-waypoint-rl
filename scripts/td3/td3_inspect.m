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
info.options = optionStruct(o);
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
% Exploration (noisy) actions from the agent itself.
rng(1,"twister")
[obs,state] = taskReset(model,cases(1),cfg);
noisy = zeros(7,50);
for k = 1:50
    a = getAction(agent,{obs});
    noisy(:,k) = a{1};
    [obs,~,done,state] = taskStep(noisy(:,k),state,model,cfg);
    if done, break, end
end
noisy = noisy(:,1:k);
info.exploratoryUntrained = struct("steps",k,"maxAbsRad",max(abs(noisy),[],"all"), ...
    "meanAbsRad",mean(abs(noisy),"all"),"fractionAtBound",mean(abs(noisy)>=0.0099,"all"), ...
    "minusGreedyStdRad",std(noisy(:)-repelem(mean(outs(:)),numel(noisy))));
if outFile~=""
    fid = fopen(outFile,"w","n","UTF-8"); c = onCleanup(@()fclose(fid));
    fprintf(fid,"%s\n",jsonencode(info,PrettyPrint=true));
end
end

function s = optionStruct(o)
s = struct();
for p = string(properties(o)).'
    v = o.(p);
    if isobject(v)
        s.(p) = optionStruct(v);
        s.(p).class = class(v);
    else
        s.(p) = v;
    end
end
end

function d = describeApprox(a)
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
