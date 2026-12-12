function report = checkTD3RunRecords()
% R5 (Hephaestus pass 2, 12 Dec 2026): malformed run, checkpoint and evaluation records are isolated.
% Builds fake folders under tempdir only; starts no MATLAB worker, no training, no evaluation.
root = string(tempname); mkdir(root); cleanup = onCleanup(@()rmdir(root,"s"));
now_ = string(datetime("now",Format="yyyy-MM-dd'T'HH:mm:ss"));
good = struct("schema","td3-state/1","runId","td3-dev-20261212-030000-001","mode","development","name","ok", ...
    "status","completed","globalSteps",10,"budget",10,"episodes",1,"lastCheckpoint",[],"pid",0, ...
    "startedAt",now_,"updatedAt",now_);
put(root,"td3-dev-20261212-030000-001","state.json",jsonencode(good))
put(root,"td3-dev-20261212-030000-002","state.json",jsonencode(rmfield(good,"budget")))         % missing field
bad = good; bad.updatedAt = "yesterday";
put(root,"td3-dev-20261212-030000-003","state.json",jsonencode(bad))                          % invalid date
put(root,"td3-dev-20261212-030000-004","state.json","{not json")                              % not JSON
put(root,"td3-dev-20261212-030000-005","state.json","[1,2,3]")                                % wrong shape
starting = rmfield(good,"pid"); starting.status = "starting";                                  % launcher's state
put(root,"td3-dev-20261212-030000-006","state.json",jsonencode(starting))
put(root,"td3-dev-20261212-030000-006","worker.pid","4242424")
runs = td3_list_runs(root);
status = @(id) runs.Status(runs.RunId==id | endsWith(runs.Folder,id));
assert(height(runs)==6,"Expected 6 runs, got %d",height(runs))
assert(status("030000-001")=="completed","good run: %s",status("030000-001"))
for id = ["030000-002","030000-003","030000-004","030000-005"]
    assert(status(id)=="unreadable","%s: %s",id,status(id))
end
s = td3_run_state(fullfile(root,"td3-dev-20261212-030000-002"));
assert(contains(s.message,"budget"),"Reason should name the field: %s",s.message)
s6 = td3_run_state(fullfile(root,"td3-dev-20261212-030000-006"));
assert(s6.pid==4242424 && string(s6.status)=="starting","worker.pid not used: %s",jsonencode(s6))

% Checkpoint manifest: one good entry, one malformed entry (skipped), then an unreadable manifest (error)
run = fullfile(root,"td3-dev-20261212-030000-001");
mkdir(fullfile(run,"checkpoints","ckpt-0000010")); put(run,"checkpoints/ckpt-0000010","agent.mat","x")
e = struct("id","ckpt-0000010","kind","stage-end","stage",1,"stageSteps",10,"globalSteps",10,"episode",1, ...
    "learnCallsTotal",1,"savedAt",now_,"bytes",1,"verified",true,"file","checkpoints/ckpt-0000010/agent.mat");
put(run,"checkpoints","manifest.json",jsonencode(struct("checkpoints",{{e,struct("id","broken")}})))
w = warning("off","td3:checkpoints"); ck = td3_checkpoints(run); warning(w)
assert(height(ck)==1 && ck.Id=="ckpt-0000010","Checkpoint table: %d rows",height(ck))
put(run,"checkpoints","manifest.json","{oops")
try td3_checkpoints(run); error("check:noerror","unreadable manifest accepted"); catch err
    assert(err.identifier=="td3:checkpoints",err.message)
end

% Evaluation index: completed, legacy completed, failed, interrupted, unreadable
put(root,"td3-eval-20261212-030000-001","eval-state.json",jsonencode(struct("status","completed","message","3/10")))
put(root,"td3-eval-20261212-030000-001","eval.json",jsonencode(struct("schema","td3-eval/1","runId","r","checkpoint","policy.mat", ...
    "successes",3,"cases",10,"waypoints",20,"medianFinalErrorM",0.02,"createdAt",now_)))
put(root,"td3-eval-20261212-030000-002","eval.json",jsonencode(struct("schema","td3-eval/1","successes",1,"cases",10)))
put(root,"td3-eval-20261212-030000-003","eval-state.json",jsonencode(struct("status","failed","message","Evaluation failed")))
put(root,"td3-eval-20261212-030000-004","eval-state.json",jsonencode(struct("status","running","message","…")))
put(root,"td3-eval-20261212-030000-004","worker.pid","4242424")
put(root,"td3-eval-20261212-030000-005","eval-state.json","{oops")
ev = td3_list_evals(root);
expect = ["unreadable","interrupted","failed","completed","completed"];   % newest first
assert(isequal(ev.Status.',expect),"Eval statuses: %s",strjoin(ev.Status,", "))
assert(ev.Successes(end)==3 && ev.Cases(end)==10,"Eval numbers not read")
assert(~any(startsWith(td3_list_runs(root).RunId,"td3-eval-")),"Evaluations listed as runs")
report = struct("runs",runs.Status.',"evals",ev.Status.',"checkpoints",height(ck));
disp(report)
end

function put(root,sub,name,text)
folder = fullfile(root,sub);
if ~isfolder(folder), mkdir(folder); end
writelines(string(text),fullfile(folder,name))
end
