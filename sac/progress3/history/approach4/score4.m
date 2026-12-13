function t=score4(agent,model,cfg,cases,path)
assert(~isfolder(path))
mkdir(path)
rows=cell(numel(cases),1);
for k=1:numel(cases)
    [r,tr]=checkedRoute4(agent,model,cfg,cases(k),1.6);
    writetable(tr,fullfile(path,"trace-"+cases(k).id+".csv"))
    r.Steps=height(tr);
    for j=1:4
        mask=tr.ActiveWaypoint==j;
        closest=min([inf;tr.ErrorM(mask)]);
        r.("Closest"+j)=closest;
        r.("Entered"+j)=closest<=.02;
        r.("Hold"+j)=max([0;tr.Dwell(mask);10*tr.WaypointEvent(mask)]);
    end
    rows{k}=r;
end
t=vertcat(rows{:});
writetable(t,fullfile(path,"episodes.csv"))
fprintf("%s %d/%d, %d violations, %d evaluation steps\n",path,sum(t.Success),height(t),sum(t.Collision|t.JointLimit),sum(t.Steps))
end
