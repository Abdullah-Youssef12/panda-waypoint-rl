function runDir = td3_launch(spec)
% Start td3_train in a separate background MATLAB process and return at once.
% The launcher writes the "starting" state.json before the worker exists and never after it starts,
% so td3_train is then the only state writer. The worker's process id goes to worker.pid.
% If the process cannot start, state.json says "failed" with the reason and the error is rethrown.
arguments
    spec (1,1) struct
end
checks = td3_preflight(spec);
bad = checks(checks.Status=="fail",:);
assert(isempty(bad),"td3:launch","Preflight failed: %s",strjoin(bad.Check+": "+bad.Detail,"; "))
runDir = string(makeRunFolder("td3-"+spec.mode));
save(fullfile(runDir,"spec.mat"),"spec")
[~,runId] = fileparts(runDir);
now_ = string(datetime("now",Format="yyyy-MM-dd'T'HH:mm:ss"));
s = struct("schema","td3-state/1","runId",runId,"mode",spec.mode,"name",spec.name, ...
    "status","starting","stage",0,"globalSteps",0,"budget",spec.budget,"episodes",0, ...
    "lastCheckpoint",[],"stopRequested",false,"message","Starting a background MATLAB worker", ...
    "error","","startedAt",now_,"updatedAt",now_);
writeState(runDir,s)
try
    pid = td3StartMatlab(fullfile(runDir,"worker.log"),"td3Worker",runDir);
catch err
    s.status = "failed"; s.message = "The background MATLAB worker could not be started";
    s.error = string(err.message); s.updatedAt = string(datetime("now",Format="yyyy-MM-dd'T'HH:mm:ss"));
    writeState(runDir,s)
    rethrow(err)
end
writelines(string(pid),fullfile(runDir,"worker.pid"))
end

function writeState(runDir,s)
tmp = fullfile(runDir,"state.json.launch.tmp");   % never the worker's temporary file
writelines(jsonencode(s,PrettyPrint=true),tmp)
movefile(tmp,fullfile(runDir,"state.json"),"f")
end
