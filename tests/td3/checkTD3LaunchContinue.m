function report = checkTD3LaunchContinue()
% S2 (Nyx, 12 Dec 2026): launch -> stop -> continue through the real background entry point.
% Starts two short background workers, one after the other (a second MATLAB process each time).
% Then evaluates the finished continuation through td3_evaluate_launch and checks td3_list_evals.
% Run it when no long training run shares the CPU. Takes about 4-6 minutes.
spec = td3RunSpec("smoke",name="launch-continue-check");
d1 = td3_launch(spec);
assert(isfile(fullfile(d1,"worker.pid")),"td3_launch wrote no worker.pid")   % R4: launcher writes only before start
waitFor(d1,["running","failed"],0.5);        % a STOP_REQUEST made before the worker starts is refused
td3_request_stop(d1)                       % the worker stops at its next 20-step stop poll
s1 = waitFor(d1,["stopped","completed","failed"],5);
assert(s1.status=="stopped","First worker ended as %s: %s",s1.status,s1.error)
ck = td3_checkpoints(d1);
assert(height(ck)>=1 && ck.Kind(end)=="stop","No stop checkpoint in %s",d1)

c = spec; c.resumeFrom = d1;               % the run folder: its latest checkpoint
checks = td3_preflight(c);
row = checks(checks.Check=="Resume",:);
assert(row.Status=="pass" && startsWith(row.Detail,"continue-nonexact"),"Preflight resume row: %s",row.Detail)
d2 = td3_launch(c);
s2 = waitFor(d2,["stopped","completed","failed"],5);
assert(s2.status=="completed","Continued worker ended as %s: %s",s2.status,s2.error)
run = jsondecode(fileread(fullfile(d2,"run.json")));
e = readtable(fullfile(d2,"episodes.csv"));
assert(run.resume.kind=="continue-nonexact" && run.resume.parent.globalSteps==ck.GlobalSteps(end) && ...
    ck.GlobalSteps(end)+sum(e.Steps)==spec.budget && isfile(fullfile(d2,"policy.mat")), ...
    "Continued run: %s",jsonencode(run.resume))
% R2: background evaluation of the finished continuation, then the index
evalDir = td3_evaluate_launch(d2);
ev = waitEval(evalDir);
assert(ev.Status=="completed" && ev.Cases==10,"Evaluation ended as %s: %s",ev.Status,ev.Message)
report = struct("stopped",d1,"stopCheckpoint",ck.Id(end),"continued",d2,"kind",string(run.resume.kind), ...
    "preflight",row.Detail,"evaluation",evalDir,"successes",ev.Successes);
disp(report)
end

function s = waitFor(runDir,statuses,period)
deadline = tic;
while true
    s = td3_run_state(runDir);
    if any(s.status==statuses) || toc(deadline)>600
        return
    end
    pause(period)
end
end

function row = waitEval(evalDir)
deadline = tic;
while true
    ev = td3_list_evals(fileparts(evalDir));
    row = ev(ev.Folder==evalDir,:);
    if any(row.Status==["completed","failed","interrupted","unreadable"]) || toc(deadline)>900
        return
    end
    pause(5)
end
end
