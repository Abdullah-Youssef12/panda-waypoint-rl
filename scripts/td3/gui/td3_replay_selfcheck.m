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
for k = unique([1 r.n])
    r.render(k); frame = r.frame(k);
    assert(isequal(frame.q,r.trace{k,compose("Q%d",1:7)}'));
    assert(frame.rewardTarget==r.trace.ActiveWaypoint(k));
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
