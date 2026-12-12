function report = checkTD3Continuation(otherRun)
% Checks for the Nyx review of 12 Dec 2026, on short runs (about 2,000 steps in all):
% B2 continuation labels, S1 reward refusal and option defaults, S2 preflight rule, S3 atomic lock,
% S4 non-resumable emergency dump, S5 identity checks. otherRun: an existing finished run with policy.mat
% (read only), for the evaluator identity check.
cfg = projectConfig;
report = struct;

%% 1. Fresh 2,000-step dev run: stage ends at 400/1000/2000, a periodic checkpoint every 100 steps
base = td3RunSpec("dev",budget=2000,checkpointEvery=100,name="nyx-fix-check");
d0 = td3_train(base);
ck = td3_checkpoints(d0);
run0 = jsondecode(fileread(fullfile(d0,"run.json")));
assert(isfield(run0.source,"td3Digest") && isfield(run0,"caseDigest"),"run.json lacks the source or case identity")
info = arrayfun(@(k) load(fullfile(fileparts(ck.File(k)),"agent.mat"),"checkpoint").checkpoint,1:height(ck));
assert(all(arrayfun(@(c) isfield(c,"configuration") && isfield(c,"td3Digest"),info)),"Checkpoints lack config or code digest")
boundary = arrayfun(@(c) c.stageUsed(c.stage)>=c.stageBudget(c.stage),info);
mid = find(~boundary,1); edge = find(boundary & [info.stage]<3,1);
assert(~isempty(mid) && ~isempty(edge),"Need a mid-stage and a stage-end checkpoint (got %s)",strjoin(ck.Id,", "))
report.checkpoints = ck.Id.';

%% 2. Labels (B2) and the shared rule in preflight (S2)
digest = td3SourceSnapshot("").td3Digest;
s = base; s.resumeFrom = fileparts(ck.File(edge));
report.edgeKind = td3Continuation(info(edge),s,cfg,digest);
s.resumeFrom = fileparts(ck.File(mid));
report.midKind = td3Continuation(info(mid),s,cfg,digest);
assert(report.edgeKind=="resume" && report.midKind=="continue-nonexact","Wrong labels: %s / %s", ...
    report.edgeKind,report.midKind)
checks = td3_preflight(s);
row = checks(checks.Check=="Resume",:);
assert(row.Status=="pass" && startsWith(row.Detail,"continue-nonexact"),"Preflight resume row: %s",row.Detail)
report.preflightResume = row.Detail;
w = s; w.name = "nyx-fix-warm"; w.overrides = struct("ExplorationStd",0.2); w.approvalNote = "check only";
report.warmKind = td3Continuation(info(edge),w,cfg,digest);
assert(report.warmKind=="warm-start","Changed overrides should warm-start")

%% 3. Continue from the mid-stage checkpoint: non-exact label, parent counters kept apart
d1 = td3_train(s);
run1 = jsondecode(fileread(fullfile(d1,"run.json")));
e1 = readtable(fullfile(d1,"episodes.csv"));
assert(run1.resume.kind=="continue-nonexact" && run1.resume.parent.globalSteps==info(mid).globalSteps, ...
    "Continued run.json: %s",jsonencode(run1.resume))
assert(info(mid).globalSteps+sum(e1.Steps)==base.budget,"Continued run did not finish the budget")
report.continued = d1;

%% 4. Reward change refused before any folder is made (S1)
r = s; r.name = "nyx-fix-reward"; r.rewardOverrides = struct("waypoint",10); r.approvalNote = "check only";
before = numel(dir(fullfile(fileparts(d0),"td3-dev-*")));
report.rewardRefused = refuses(@() td3_train(r),"another reward");
assert(report.rewardRefused && numel(dir(fullfile(fileparts(d0),"td3-dev-*")))==before, ...
    "A reward change was not refused cleanly")
checks = td3_preflight(r);
assert(checks.Status(checks.Check=="Resume")=="fail","Preflight passed a reward change")

%% 5. Warm-start options come back to the defaults (S1)
agent = td3LoadCheckpoint(fileparts(ck.File(edge)));
td3ApplyOverrides(agent,struct("ExplorationStd",0.2,"MiniBatchSize",128));
td3ApplyOverrides(agent,struct(),true);
now_ = jsondecode(jsonencode(td3OptionStruct(agent.AgentOptions)));
assert(isequaln(now_,run0.agentOptions),"Defaults plus no overrides differ from a fresh run's options")
td3ApplyOverrides(agent,struct("ExplorationStd",0.2),true);
assert(agent.AgentOptions.ExplorationModel.StandardDeviation==0.2,"Override not applied over the defaults")
report.defaultsRestored = true;

%% 6. Atomic lock (S3): an existing run.lock, live or stale, is never taken over
d2 = string(makeRunFolder("td3-dev")); spec = base; save(fullfile(d2,"spec.mat"),"spec")
writelines("999999",fullfile(d2,"run.lock"))
report.lockRefused = refuses(@() td3_train(base,RunFolder=d2),"already has run.lock");
assert(report.lockRefused && ~isfile(fullfile(d2,"events.csv")),"A foreign run.lock was taken over")
assert(~java.io.File(char(fullfile(d2,"run.lock"))).createNewFile(),"Lock creation is not exclusive")

%% 7. A training error leaves a non-resumable dump, not a checkpoint (S4)
d3 = string(makeRunFolder("td3-smoke")); spec = td3RunSpec("smoke",name="nyx-fix-error");
save(fullfile(d3,"spec.mat"),"spec")
mkdir(fullfile(d3,"plots","stage-1.png"))   % the stage-1 plot cannot be written: error after train()
report.errorRethrown = refuses(@() td3_train(spec,RunFolder=d3),"");
state = jsondecode(fileread(fullfile(d3,"state.json")));
note = jsondecode(fileread(fullfile(d3,"emergency","emergency.json")));
assert(report.errorRethrown && state.status=="failed" && ~note.resumable && ...
    isfile(fullfile(d3,"emergency","agent.mat")) && ~isfolder(fullfile(d3,"checkpoints","ckpt-0000120")), ...
    "Error path: status %s, dump or checkpoint wrong",state.status)
assert(refuses(@() td3LoadCheckpoint(d3),""),"The failed run offered a resumable checkpoint")

%% 8. Evaluator identity (S5): today's config passes, a changed one is refused
run = jsondecode(fileread(fullfile(otherRun,"run.json")));
report.identity = td3CheckIdentity(run);
bad = run; bad.configuration.maxSteps = bad.configuration.maxSteps+1;
report.changedConfigRefused = refuses(@() td3CheckIdentity(bad),"maxSteps");
bad = run; bad.sharedSource = "0";
report.changedSourceRefused = refuses(@() td3CheckIdentity(bad),"shared task code");
assert(report.changedConfigRefused && report.changedSourceRefused,"Identity check let a change through")
disp(report)
end

function tf = refuses(f,text)
tf = false;
try
    f();
catch err
    tf = contains(err.message,text);
    if ~tf, disp("Unexpected error: "+err.message), end
end
end
