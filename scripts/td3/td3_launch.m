function runDir = td3_launch(spec)
% Start td3_train in a separate background MATLAB process and return at once.
% The run folder, spec.mat and a "starting" state.json exist before this returns.
arguments
    spec (1,1) struct
end
checks = td3_preflight(spec);
bad = checks(checks.Status=="fail",:);
assert(isempty(bad),"td3:launch","Preflight failed: %s",strjoin(bad.Check+": "+bad.Detail,"; "))
root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
runDir = string(makeRunFolder("td3-"+spec.mode));
save(fullfile(runDir,"spec.mat"),"spec")
[~,runId] = fileparts(runDir);

%% Start the worker without a console window; it writes worker.log
exe = fullfile(matlabroot,"bin","matlab.exe");
command = sprintf("cd('%s'); startup; td3Worker('%s')",replace(root,"\","/"),replace(runDir,"\","/"));
NET.addAssembly("System");
info = System.Diagnostics.ProcessStartInfo(exe, ...
    sprintf('-batch "%s" -logfile "%s"',command,fullfile(runDir,"worker.log")));
info.UseShellExecute = false;
info.CreateNoWindow = true;
proc = System.Diagnostics.Process.Start(info);
pid = double(proc.Id);

now_ = string(datetime("now",Format="yyyy-MM-dd'T'HH:mm:ss"));
s = struct("schema","td3-state/1","runId",runId,"mode",spec.mode,"name",spec.name, ...
    "status","starting","stage",0,"globalSteps",0,"budget",spec.budget,"episodes",0, ...
    "lastCheckpoint",[],"stopRequested",false,"message","Starting a background MATLAB worker", ...
    "error","","pid",pid,"startedAt",now_,"updatedAt",now_);
tmp = fullfile(runDir,"state.json.tmp");
writelines(jsonencode(s,PrettyPrint=true),tmp)
movefile(tmp,fullfile(runDir,"state.json"),"f")
end
