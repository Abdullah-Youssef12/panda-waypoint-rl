function verifyProgress3
% Frozen regression only. Run from sac with verifyProgress3.
root=fileparts(mfilename('fullpath'));
addpath(genpath(fullfile(root,"src")),fullfile(root,"approach3"));
base=fullfile(root,"progress3","seed201");
[controller,cfg]=loadApproach4;
model=pandaModel(cfg);
cases=sampleCases(model,cfg,201,10,3);
historical=load(fullfile(base,"cases.mat"),"cases");
total=0;
for j=1:10
    c=cases(j);
    old=historical.cases(j);
    assert(isequal(c.q0,old.q0) && isequal(c.targets,old.targets) && c.id==old.id)
    [row,t]=rolloutCase(controller,model,cfg,c);
    ref=readtable(fullfile(base,"traces","trace-"+c.id+".csv"));
    assert(row.Success && ~row.Collision && ~row.JointLimit && row.Waypoints==4)
    assert(height(t)==height(ref) && max(abs(t{:,:}-ref{:,1:width(t)}),[],"all")<1e-7)
    k=find(t.WaypointEvent);
    assert(isequal(t.ActiveWaypoint(k),(1:4)'))
    for i=k'
        assert(all(t.HoldEvent(i-9:i)) && all(t.ErrorM(i-10:i)<=cfg.positionTolerance))
    end
    total=total+height(t);
    fprintf("%s PASS %d steps, %.4f cm\n",c.id,height(t),100*row.FinalErrorM);
end
assert(total==1393)
fprintf("PASS 10 routes, 40 holds, %d evaluation steps, no learning.\n",total)
end
