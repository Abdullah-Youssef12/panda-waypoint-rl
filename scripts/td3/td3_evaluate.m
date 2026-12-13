function evalDir = td3_evaluate(source,options)
% Frozen greedy TD3 evaluation; defaults to the same 10 tuning cases as evaluate("tuning").
% Seed and Count select development validation cases; final-evaluation and training seeds are refused.
% source: a finished run folder (its policy.mat) or a checkpoint folder.
% Refuses a run whose config or shared task code differs from today's (td3CheckIdentity); the run's and
% today's TD3 code digests are recorded in eval.json.
% EvalFolder (optional, set by td3_evaluate_launch): the folder made for this evaluation. Plain
% td3_evaluate(source) is unchanged. Status goes to eval-state.json: running, then completed or failed.
arguments
    source (1,1) string
    options.EvalFolder (1,1) string = ""
    options.Seed (1,1) double = NaN
    options.Count (1,1) double = 10
end
evalDir = options.EvalFolder;
try
    cfg = projectConfig;
    [seed,count] = td3EvaluationOptions(cfg,options.Seed,options.Count);
    if isfile(fullfile(source,"policy.mat"))
        agent = load(fullfile(source,"policy.mat")).agent;
        runDir = source; checkpoint = "policy.mat";
    else
        [agent,ck,folder] = td3LoadCheckpoint(source);
        runDir = fileparts(fileparts(folder)); checkpoint = string(ck.id);
    end
    run = jsondecode(fileread(fullfile(runDir,"run.json")));
    identity = td3CheckIdentity(run);   % before anything is measured
    if isfield(run,"rewardOverrides")   % score with the reward the agent was trained on
        for key = string(fieldnames(run.rewardOverrides)).'
            cfg.reward.(key) = run.rewardOverrides.(key);
        end
    end

    if evalDir==""
        evalDir = string(makeRunFolder("td3-eval"));
    else
        assert(isfolder(evalDir) && ~isfile(fullfile(evalDir,"eval.json")) && ~isfile(fullfile(evalDir,"cases.mat")), ...
            "td3:eval","%s is not an unused evaluation folder",evalDir)
    end
    td3EvalState(evalDir,"running",sprintf("Greedy rollouts on %d cases, seed %d",count,seed), ...
        struct("source",source,"runId",run.runId,"checkpoint",checkpoint,"pid",matlabProcessID))
    model = pandaModel(cfg);
    cases = sampleCases(model,cfg,seed,count,3);
    save(fullfile(evalDir,"cases.mat"),"cases","cfg")
    variant = struct();   % TD3-only variant (run 4): the agent sees what it saw in training
    if isfield(run,"spec") && isfield(run.spec,"variant"), variant = run.spec.variant; end
    [variant,variantText] = td3Variant(variant);
    [results,summary] = evaluateCases({td3Controller(agent,variant,cfg)},"TD3",model,cfg,cases,evalDir);
    info = struct("schema","td3-eval/1","runId",run.runId,"runName",run.name,"source",source, ...
        "checkpoint",checkpoint,"seed",seed,"cases",numel(cases),"policy","greedy (no exploration)","variant",variantText, ...
        "reward",cfg.reward,"rewardDiffersFromShared",~isequal(cfg.reward,projectConfig().reward), ...
        "successes",sum(results.Success),"waypoints",sum(results.Waypoints), ...
        "jointLimits",sum(results.JointLimit),"collisions",sum(results.Collision), ...
        "medianFinalErrorM",median(results.FinalErrorM),"validationSummary",td3ValidationSummary(results), ...
        "sharedSource",sharedSourceFingerprint,"identity",identity, ...
        "matlab",version,"createdAt",string(datetime("now","Format","yyyy-MM-dd'T'HH:mm:ss")));
    writelines(string(jsonencode(info,PrettyPrint=true)),fullfile(evalDir,"eval.json"))
    td3EvalState(evalDir,"completed",sprintf("%d/%d cases succeeded",info.successes,info.cases), ...
        struct("source",source,"runId",run.runId,"checkpoint",checkpoint))
    disp(summary)
catch err
    if evalDir~=""
        try td3EvalState(evalDir,"failed","Evaluation failed",struct("source",source,"error",string(err.message))); catch; end
    end
    rethrow(err)
end
end
