function checkTD3Telemetry(runDir)
% Check TD3 spec validation, preflight, run state and a finished run's telemetry files.
%% Spec validation
spec = td3RunSpec("smoke");
assert(spec.budget==600 && spec.monitor==false && spec.name=="baseline-defaults")
mustFail(@() td3RunSpec("smoke",budget=1000),"smoke budget")
mustFail(@() td3RunSpec("dev",overrides=struct("ExplorationStd",0.003)),"override without a note")
mustFail(@() td3RunSpec("dev",overrides=struct("Nope",1),name="x",approvalNote="y"),"unknown override")

%% Preflight
checks = td3_preflight(spec);
assert(~any(checks.Status=="fail"),"Preflight failed:\n%s",formattedDisplayText(checks))

%% Interrupted detection on a fake run (pid that cannot exist, old timestamp)
fake = fullfile(tempdir,"td3-fake-"+string(randi(1e9)));
mkdir(fake)
cleaner = onCleanup(@() rmdir(fake,"s"));
s = struct("schema","td3-state/1","runId","fake","mode","dev","name","x","status","running", ...
    "globalSteps",10,"budget",600,"lastCheckpoint",[],"pid",999999999, ...
    "startedAt","2026-01-01T00:00:00","updatedAt","2026-01-01T00:00:00");
writelines(jsonencode(s),fullfile(fake,"state.json"))
r = td3_run_state(fake);
assert(r.status=="interrupted" && r.interrupted && r.stale,"Interrupted run not detected")
assert(td3_run_state(fullfile(tempdir,"td3-none")).status=="missing")
writelines("not json",fullfile(fake,"state.json"))
assert(td3_run_state(fake).status=="unreadable","A damaged state.json was not reported")
assert(td3ProcessAlive(matlabProcessID) && ~td3ProcessAlive(999999999))

%% A finished run's files agree with each other
if nargin>0
    st = td3_run_state(runDir);
    e = readtable(fullfile(runDir,"episodes.csv"),TextType="string");
    l = readtable(fullfile(runDir,"learning.csv"),TextType="string");
    assert(st.status=="completed" && isfile(fullfile(runDir,"policy.mat")))
    assert(sum(e.Steps)==st.budget && e.GlobalStep(end)==st.globalSteps)
    assert(isequal(e.Episode,l.Episode) && isequal(e.GlobalStep,l.GlobalStep))
    terms = e{:,["RewardProgress","RewardHold","RewardWaypoint","RewardSuccess", ...
        "RewardActionChange","RewardStepCost","RewardTimeout","RewardFailure"]};
    assert(max(abs(sum(terms,2)-e.Return))<1e-6,"Reward terms do not add up to the return")
    assert(l.LearnCallsTotal(end)==st.learnCalls && sum(l.LearnCalls)==st.learnCalls)
    m = jsondecode(fileread(fullfile(runDir,"checkpoints","manifest.json")));
    assert(all([m.checkpoints.verified]) && string(m.latest)==string(st.lastCheckpoint.id))
    stages = accumarray(e.Stage,e.Steps).';
    assert(isequal(stages,st.stageBudget(:).'),"Stage steps do not match the budget")
    fprintf("Run %s: %d episodes, %d learn calls, files consistent\n",st.runId,height(e),st.learnCalls)
end
disp("TD3 telemetry checks passed")
end

function mustFail(f,what)
try
    f();
catch
    return
end
error("Expected an error: %s",what)
end
