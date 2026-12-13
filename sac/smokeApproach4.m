function smokeApproach4
root = fileparts(mfilename('fullpath'));
addpath(genpath(fullfile(root,"src")),fullfile(root,"approach3"));
[controller,cfg] = loadApproach4;
model = pandaModel(cfg);
routes = sampleCases(model,cfg,10033,1,3,[1;0;0]);
[row,trace] = rolloutCase(controller,model,cfg,routes(1));
reference = readtable(fullfile(root,"smoke","trace-10033-001.csv"));
columns = compose("Requested%d",1:7);
assert(row.Success && row.Waypoints==4 && ~row.Collision && ~row.JointLimit);
assert(height(trace)==height(reference));
assert(isequal(trace.WaypointEvent,reference.WaypointEvent));
assert(max(abs(trace{:,columns}-reference{:,columns}),[],"all")<1e-8);
fprintf("Approach 4 passed %s with four ordered holds in %d steps.\n",row.CaseId,height(trace))
end
