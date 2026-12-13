function [obs,state] = taskReset(model,caseData,cfg)
% Check a reachable episode and clear its waypoint and action memory.

%% 1. Check the start and targets
validateattributes(caseData.q0,{'numeric'},{'real','finite','size',[7 1]})
waypointCount = 4;
if isfield(cfg,"curriculumWaypoints")
    waypointCount = cfg.curriculumWaypoints;
    validateattributes(waypointCount,{'numeric'},{'scalar','integer','>=',1,'<=',4})
end
validateattributes(caseData.targets,{'numeric'},{'real','finite','size',[3 waypointCount]})
assert(pandaSafety(model,caseData.q0)=="","Invalid episode start")
position = pandaPose(model,caseData.q0);
points = [position caseData.targets];
assert(all(points>=cfg.workspaceMin & points<=cfg.workspaceMax,'all'), ...
    "Start and targets must be inside the task box")
validateattributes(caseData.witness,{'numeric'},{'real','finite','size',[7 waypointCount+1]})
assert(norm(caseData.witness(:,1)-caseData.q0)<1e-12,"Witness starts at wrong pose")

%% 2. Verify the witness route fits the episode
routeSteps = 0;
for j = 1:waypointCount
    first = caseData.witness(:,j);
    last = caseData.witness(:,j+1);
    assert(norm(pandaPose(model,last)-caseData.targets(:,j))<1e-10,"Witness target mismatch")
    steps = ceil(max(abs(last-first)./cfg.maxIncrement));
    routeSteps = routeSteps+steps;
    for k = 1:max(1,steps)
        q = first+(last-first)*k/max(1,steps);
        assert(pandaSafety(model,q)=="","Unsafe witness route")
    end
end
assert(routeSteps+waypointCount*cfg.holdSteps<=cfg.maxSteps,"Witness exceeds episode budget")

%% 3. Clear task memory
state = struct("q",caseData.q0,"position",position, ...
    "targets",caseData.targets,"active",1,"dwell",0,"steps",0,"completed",0, ...
    "previous",zeros(7,1),"requested",zeros(7,1),"clipped",zeros(7,1), ...
    "candidate",caseData.q0,"holdEvent",0,"waypointEvent",0,"successEvent",0, ...
    "timeoutEvent",0,"reason","","error",norm(caseData.targets(:,1)-position), ...
    "caseId",caseData.id);
obs = taskObservation(state,cfg);
end
