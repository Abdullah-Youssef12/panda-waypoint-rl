function td3_replay_selfcheck(source,which)
% Read-only check using an existing saved training episode or evaluation case.
arguments
    source (1,1) string
    which = 1
end
f = uifigure('Visible','off'); cleanup = onCleanup(@() closeIfValid(f));
ax = uiaxes(uigridlayout(f,[1 1]));
figuresBefore = numel(findall(groot,'Type','figure'));
timersBefore = numel(timerfindall);
r = td3_replay(source,which,Parent=ax);
replayCleanup = onCleanup(@() r.close());
assert(numel(findall(groot,'Type','figure'))==figuresBefore);
assert(numel(timerfindall)==timersBefore); % Embedded replay owns no timer.
assert(r.n==height(r.trace) && r.n>0);
r.render(0); zero = r.frame(0); assert(zero.step==0);
assert(zero.active==r.startWaypoint && zero.completed==0);
assert(contains(r.label,"starts at W"+r.startWaypoint));
if isfile(fullfile(source,'run.json'))
    episodes = readtable(fullfile(source,'episodes.csv'),TextType="string");
    rows = readtable(fullfile(source,'traces','index.csv'),TextType="string");
    row = find(rows.Episode==which,1);
    cases = jsondecode(fileread(fullfile(source,'cases.json'))); cases = cases.("stage"+rows.Stage(row));
    c = cases(strcmp(string({cases.id}),r.caseId));
    targets = c.targets; if size(targets,1)~=3, targets = targets.'; end
    assert(abs(zero.distance-norm(zero.position-targets(:,r.startWaypoint)))<1e-12);
    if ismember('StartWaypoint',episodes.Properties.VariableNames)
        assert(r.startWaypoint==episodes.StartWaypoint(episodes.Episode==which));
        if r.startWaypoint>1
            if isfield(c,'witness')
                witness = c.witness; if size(witness,1)~=7, witness = witness.'; end
                assert(isequal(zero.q,witness(:,r.startWaypoint)));
            else
                assert(norm(zero.q+r.trace{1,compose("Increment%d",1:7)}'-r.trace{1,compose("Q%d",1:7)}')<1e-12);
                assert(contains(r.resetSource,'CSV precision'));
            end
        end
    else
        assert(r.startWaypoint==1);
    end
end
for k = unique([1 r.n])
    r.render(k); frame = r.frame(k);
    assert(isequal(frame.q,r.trace{k,compose("Q%d",1:7)}'));
    assert(frame.rewardTarget==r.trace.ActiveWaypoint(k));
    assert(frame.completed==r.trace.Completed(k));
    assert(frame.active==min(r.startWaypoint+frame.completed,4));
    assert(frame.recordedErrorM==r.trace.ErrorM(k));
    assert(isequal(frame.increment,r.trace{k,compose("Increment%d",1:7)}));
    assert(~ismissing(frame.reason));
    if ismember('Reason',r.trace.Properties.VariableNames) && ismissing(r.trace.Reason(k))
        assert(frame.reason==""); % Empty running-step reasons must remain renderable text.
    end
end
r.close(); assert(isvalid(ax));
assert(numel(timerfindall)==timersBefore);
standalone = td3_replay(source,which);
standaloneCleanup = onCleanup(@() standalone.close());
assert(isvalid(standalone.figure));
standalone.render(standalone.n); standalone.close();
assert(numel(timerfindall)==timersBefore);
disp('TD3_REPLAY_SELFCHECK_PASS (saved trace only)');
end

function closeIfValid(f)
if isvalid(f), close(f); end
end
