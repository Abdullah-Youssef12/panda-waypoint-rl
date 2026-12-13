function evalDir = td3_evaluate_launch(runDir,checkpointId,options)
% Start td3_evaluate in a background MATLAB process and return at once (the GUI's Evaluate path).
% checkpointId "" evaluates the finished run's policy.mat; otherwise a verified checkpoint id from
% td3_checkpoints. A run whose config or shared code differs from today's is refused here, before any
% folder is made. The new output/td3-eval-<stamp>/ holds eval-state.json ("starting") when this returns;
% the worker moves it to running, then completed (with eval.json) or failed. td3_list_evals is the index.
arguments
    runDir (1,1) string
    checkpointId (1,1) string = ""
    options.Seed (1,1) double = NaN
    options.Count (1,1) double = 10
end
[seed,count] = td3EvaluationOptions(projectConfig,options.Seed,options.Count);
if checkpointId==""
    assert(isfile(fullfile(runDir,"policy.mat")),"td3:eval","%s has no policy.mat; choose a checkpoint",runDir)
    source = runDir;
else
    ck = td3_checkpoints(runDir);
    row = ck(ck.Id==checkpointId,:);
    assert(height(row)==1,"td3:eval","No verified checkpoint %s in %s",checkpointId,runDir)
    source = string(fileparts(row.File));
end
run = jsondecode(fileread(fullfile(runDir,"run.json")));
td3CheckIdentity(run);
evalDir = string(makeRunFolder("td3-eval"));
meta = struct("source",source,"runId",run.runId,"checkpoint",ternary(checkpointId=="","policy.mat",checkpointId));
td3EvalState(evalDir,"starting","Starting a background MATLAB evaluation",meta)
try
    if isnan(options.Seed) && options.Count==10   % preserve the existing default worker call
        pid = td3StartMatlab(fullfile(evalDir,"worker.log"),"td3_evaluate",source,"EvalFolder",evalDir);
    else
        % td3StartMatlab serialises arguments as strings; the worker converts validated numbers.
        pid = td3StartMatlab(fullfile(evalDir,"worker.log"),"td3_evaluate_worker", ...
            source,evalDir,compose("%.0f",seed),compose("%.0f",count));
    end
catch err
    meta.error = string(err.message);
    td3EvalState(evalDir,"failed","The background MATLAB evaluation could not be started",meta)
    rethrow(err)
end
writelines(string(pid),fullfile(evalDir,"worker.pid"))
end

function v = ternary(c,a,b)
if c, v = a; else, v = b; end
end
