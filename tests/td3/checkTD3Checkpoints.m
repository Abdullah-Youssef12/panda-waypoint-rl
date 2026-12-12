function report = checkTD3Checkpoints(fullRun)
% Gate 2 checks on a finished dev run: reload, refusal of bad checkpoints, resume against the
% uninterrupted run, and warm-start labelling. Writes nothing into fullRun.
gap = @(a,b) max(abs(td3Weights(a)-td3Weights(b)));
ck = td3_checkpoints(fullRun);
assert(height(ck)>=2,"Need at least two checkpoints")
full = load(fullfile(fullRun,"policy.mat")).agent;
spec = load(fullfile(fullRun,"spec.mat")).spec;
made = jsondecode(fileread(fullfile(fullRun,"run.json")));
assert(isfield(made,"source"),"Make fullRun with the current code: older runs record no config, so they only warm-start")

%% 1. Reload keeps the buffer, optimiser and targets
[a,c] = td3LoadCheckpoint(ck.File(1).replace("\agent.mat","").replace("/agent.mat",""));
report.bufferLength = a.ExperienceBuffer.Length;
assert(report.bufferLength>0 && c.globalSteps==ck.GlobalSteps(1),"Buffer or counters not restored")

%% 2. Refusals
bad = fullfile(tempdir,"td3-bad-"+string(randi(1e9)),"checkpoints","ckpt-0000001");
mkdir(bad); cleaner = onCleanup(@() rmdir(fileparts(fileparts(bad)),"s"));
writelines("not a mat file",fullfile(bad,"agent.mat")); writelines("{}",fullfile(bad,"checkpoint.json"))
report.refusedCorrupt = refuses(@() td3LoadCheckpoint(bad));
report.refusedPartial = refuses(@() td3LoadCheckpoint(bad+".partial"));
assert(report.refusedCorrupt && report.refusedPartial,"A bad checkpoint was accepted")

%% 3. Resume from each checkpoint except the last and compare with the uninterrupted run
report.resume = table('Size',[0 5],'VariableTypes',["string","string","double","double","string"], ...
    'VariableNames',["From","Kind","MaxWeightGap","ReturnGap","Run"]);
for k = 1:height(ck)-1
    s = spec; s.resumeFrom = fileparts(ck.File(k));
    d = td3_train(s);
    r = jsondecode(fileread(fullfile(d,"run.json")));
    ra = load(fullfile(d,"policy.mat")).agent;
    e1 = readtable(fullfile(fullRun,"episodes.csv")); e2 = readtable(fullfile(d,"episodes.csv"));
    l2 = readtable(fullfile(d,"learning.csv"));
    assert(isequal(l2.Episode,e2.Episode) && e2.Episode(1)==ck.Episode(k)+1,"Resumed rows misaligned")
    assert(ck.GlobalSteps(k)+sum(e2.Steps)==spec.budget,"Resumed run did not finish the budget")
    tail1 = e1.Return(e1.GlobalStep>ck.GlobalSteps(k));
    n = min(numel(tail1),height(e2));
    % B2: only a stage-end checkpoint with unchanged TD3 code is "resume"; mid-stage or stop is non-exact.
    c = load(fullfile(fileparts(ck.File(k)),"agent.mat"),"checkpoint").checkpoint;
    boundary = c.stageUsed(c.stage)>=c.stageBudget(c.stage);
    expected = ternary(boundary && string(c.td3Digest)==td3SourceSnapshot("").td3Digest,"resume","continue-nonexact");
    assert(string(r.resume.kind)==expected,"%s continued as %s, expected %s",ck.Id(k),r.resume.kind,expected)
    assert(r.resume.parent.globalSteps==ck.GlobalSteps(k),"Parent counters not kept apart")
    report.resume(end+1,:) = {ck.Id(k),r.resume.kind,gap(full,ra),max(abs(tail1(1:n)-e2.Return(1:n))),d};
end
disp(report.resume)
end

function tf = refuses(f)
tf = false;
try
    f();
catch
    tf = true;
end
end


function out = ternary(c,a,b)
if c, out = a; else, out = b; end
end
