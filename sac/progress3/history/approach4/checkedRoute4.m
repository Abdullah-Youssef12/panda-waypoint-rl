function [row,trace] = checkedRoute4(agent,model,cfg,c,gain)
policy = frozenController(agent,cfg.maxIncrement);
inputs = zeros(20,cfg.maxSteps);
commands = zeros(7,cfg.maxSteps);
[row,trace] = rolloutCase(@act,model,cfg,c);
n = height(trace);
raw = inputs(:,1:n);
batch = timeAwareV1(raw,gain);
assert(max(abs(batch(13,:)-(1-(0:n-1)/cfg.maxSteps)))<1e-14)
trace.InputTime = batch(13,:).';
trace.NextTime = 1-trace.Step/cfg.maxSteps;
trace.InputOffsetX = batch(8,:).';
trace.InputOffsetY = batch(9,:).';
trace.InputOffsetZ = batch(10,:).';
requested = trace{:,compose("Requested%d",1:7)};
applied = trace{:,compose("Increment%d",1:7)};
assert(max(abs(requested-commands(:,1:n).'),[],"all")<1e-10)
expected = min(max(requested,-cfg.maxIncrement.'),cfg.maxIncrement.');
if row.Collision || row.JointLimit
    expected(end,:) = 0;
end
assert(max(abs(expected-applied),[],"all")<1e-10)
assert(max(abs(raw(14:20,2:end).'-applied(1:end-1,:)),[],"all")<1e-9)
events = find(trace.WaypointEvent);
assert(isequal(trace.ActiveWaypoint(events).',1:row.Waypoints))
for i=1:numel(events)
    span = events(i)-cfg.holdSteps:events(i);
    assert(all(trace.ActiveWaypoint(span)==i & trace.ErrorM(span)<=cfg.positionTolerance))
end
row.Steps = n;
    function a = act(obs,state)
        t = state.steps+1;
        assert(isequal(obs,taskObservation(state,cfg)))
        x = timeAwareV1(obs,gain);
        assert(abs(x(13)-(cfg.maxSteps-state.steps)/cfg.maxSteps)<1e-14)
        inputs(:,t) = obs;
        a = policy(x,state);
        commands(:,t) = a;
    end
end
