function T = td3_actor_probe(runDir,checkpointIds)
% Frozen, noise-free look at a TD3 run's actor and critic at saved checkpoints. Read-only: no
% training, no rollouts, nothing written. runDir = "fresh" gives the untrained agent (seed 401).
% Observations: the start observations of the 10 seed-201 (cfg.tuningSeed) stage-3 cases, the
% same cases as td3_evaluate. Per checkpoint, over those 10 observations:
%   ActorNorm, CriticNorm  sqrt of the sum of squares of every learnable parameter (weights and
%                          biases; CriticNorm covers both critics)
%   ActorL2, CriticL2      L2RegularizationFactor recorded in the saved agent (first critic)
%   MeanAbsAction          mean |a| of the greedy actor output (getAction(actor), no exploration),
%                          over 7 joints and 10 observations, rad
%   ActionSpread           mean over joints of the standard deviation of a across the 10
%                          observations, rad; 0 means the same action whatever the observation
%   CosDownhill            mean cosine between a and J'*e (the joint direction that moves the
%                          tool towards the target; J by finite difference of pandaPose)
%   CriticSlope            mean of 0.01*|dQ1/da| at a = 0 (central difference, h = 0.005 rad)
%   Q0                     mean Q1(s, a = 0)
arguments
    runDir (1,1) string
    checkpointIds (1,:) string = string.empty   % default: every checkpoint of the run
end
cfg = projectConfig; model = pandaModel(cfg);
cases = sampleCases(model,cfg,cfg.tuningSeed,10,3);
obs = cell(1,numel(cases)); down = obs;
for k = 1:numel(cases)
    [obs{k},s] = taskReset(model,cases(k),cfg);
    down{k} = downhill(model,s.q,obs{k}(8:10));
end
if runDir=="fresh"
    env = makeWaypointEnv(model,cfg,@() sampleCases(model,cfg,cfg.trainSeeds(1),1,1));
    prior = rng; restore = onCleanup(@() rng(prior));
    rng(cfg.agentSeed,"twister"); agents = {makeTD3(env,cfg)}; ids = "fresh"; run = "fresh";
else
    run = string(regexp(runDir,"td3-[a-z]+-\d{8}-\d{6}-\d{3}","match","once"));
    if isempty(checkpointIds)
        d = dir(fullfile(runDir,"checkpoints","ckpt-*")); checkpointIds = string({d([d.isdir]).name});
    end
    ids = checkpointIds; agents = cell(size(ids));
    for i = 1:numel(ids)
        agents{i} = load(fullfile(runDir,"checkpoints",ids(i),"agent.mat"),"agent").agent;
    end
end
rows = cell(numel(ids),1);
for i = 1:numel(ids)
    agent = agents{i}; actor = getActor(agent); critics = getCritic(agent); o = agent.AgentOptions;
    A = zeros(7,numel(obs)); cosA = zeros(1,numel(obs)); slope = cosA; q0 = cosA;
    for k = 1:numel(obs)
        a = getAction(actor,obs(k)); A(:,k) = double(a{1}); cosA(k) = cosine(A(:,k),down{k});
        g = zeros(7,1);
        for j = 1:7
            e = zeros(7,1); e(j) = 0.005;
            g(j) = (double(getValue(critics(1),obs(k),{e}))-double(getValue(critics(1),obs(k),{-e})))/0.01;
        end
        slope(k) = 0.01*norm(g); q0(k) = double(getValue(critics(1),obs(k),{zeros(7,1)}));
    end
    rows{i} = {run,ids(i),norms(actor),norms(critics),o.ActorOptimizerOptions(1).L2RegularizationFactor, ...
        o.CriticOptimizerOptions(1).L2RegularizationFactor,mean(abs(A),"all"),mean(std(A,0,2)), ...
        mean(cosA),mean(slope),mean(q0)};
end
T = cell2table(vertcat(rows{:}),VariableNames=["Run","Checkpoint","ActorNorm","CriticNorm","ActorL2", ...
    "CriticL2","MeanAbsAction","ActionSpread","CosDownhill","CriticSlope","Q0"]);
end

function n = norms(x)
n = 0;
for k = 1:numel(x)
    p = getLearnableParameters(x(k));
    n = n + sum(cellfun(@(v) sum(double(v).^2,"all"),p));
end
n = sqrt(n);
end

function d = downhill(model,q,err)
J = zeros(3,7); p0 = pandaPose(model,q);
for j = 1:7
    dq = zeros(7,1); dq(j) = 1e-5; J(:,j) = (pandaPose(model,q+dq)-p0)/1e-5;
end
d = J.'*err;
end

function c = cosine(a,b)
c = dot(a,b)/(norm(a)*norm(b)+eps);
end
