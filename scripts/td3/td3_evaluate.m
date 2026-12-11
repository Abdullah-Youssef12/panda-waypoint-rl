function evalDir = td3_evaluate(source)
% Frozen greedy evaluation of a TD3 run or checkpoint on the 10 tuning-seed cases (cfg.tuningSeed).
% Same cases and rollout as evaluate("tuning"). The final evaluation seed is never used here.
% source: a finished run folder (its policy.mat) or a checkpoint folder.
arguments
    source (1,1) string
end
cfg = projectConfig;
if isfile(fullfile(source,"policy.mat"))
    agent = load(fullfile(source,"policy.mat")).agent;
    runDir = source; checkpoint = "policy.mat";
else
    [agent,ck,folder] = td3LoadCheckpoint(source);
    runDir = fileparts(fileparts(folder)); checkpoint = string(ck.id);
end
run = jsondecode(fileread(fullfile(runDir,"run.json")));
if isfield(run,"rewardOverrides")   % score with the reward the agent was trained on
    for key = string(fieldnames(run.rewardOverrides)).'
        cfg.reward.(key) = run.rewardOverrides.(key);
    end
end
seed = cfg.tuningSeed;
assert(seed~=cfg.evaluationSeed,"td3:eval","The final evaluation seed is reserved")

model = pandaModel(cfg);
cases = sampleCases(model,cfg,seed,10,3);
evalDir = string(makeRunFolder("td3-eval"));
save(fullfile(evalDir,"cases.mat"),"cases","cfg")
[results,summary] = evaluateCases({frozenController(agent)},"TD3",model,cfg,cases,evalDir);
info = struct("schema","td3-eval/1","runId",run.runId,"runName",run.name,"source",source, ...
    "checkpoint",checkpoint,"seed",seed,"cases",numel(cases),"policy","greedy (no exploration)", ...
    "reward",cfg.reward,"rewardDiffersFromShared",~isequal(cfg.reward,projectConfig().reward), ...
    "successes",sum(results.Success),"waypoints",sum(results.Waypoints), ...
    "jointLimits",sum(results.JointLimit),"collisions",sum(results.Collision), ...
    "medianFinalErrorM",median(results.FinalErrorM),"sharedSource",sharedSourceFingerprint, ...
    "matlab",version,"createdAt",string(datetime("now","Format","yyyy-MM-dd'T'HH:mm:ss")));
writelines(string(jsonencode(info,PrettyPrint=true)),fullfile(evalDir,"eval.json"))
disp(summary)
end
