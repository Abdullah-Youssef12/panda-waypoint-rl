function [cases,starts] = curriculumBank(model,cfg,seed,stage,count)
% Build one stage's training routes and the start choices both agents will share.
% cases: validated four-target routes. Stages 1 and 2 have one or two real targets, placed last.
% The unused earlier targets repeat the start pose, so taskReset and taskStep stay unchanged.
% starts: one row per reset [route, first waypoint, elapsed steps], used in order by each agent.

%% 1. Sample the routes
if stage==3
    cases = sampleCases(model,cfg,seed,count,3);
else
    cases = shortRoutes(model,cfg,seed,count,stage,cfg.curriculumLegs(stage,:));
end
for k = 1:count
    taskReset(model,cases(k),cfg);   % full route check once per route
end

%% 2. Fix the reset order
stream = RandStream("mt19937ar",Seed=seed+500000);
draws = 60000;
edges = [0 cumsum(cfg.startShares(stage,:))];
edges(end) = 1;
first = discretize(rand(stream,draws,1),edges);
elapsed = floor(rand(stream,draws,1).*(cfg.elapsedPerSkipped*(first-1)+1));
starts = [randi(stream,count,draws,1),first,elapsed];
end

function cases = shortRoutes(model,cfg,seed,count,targets,legs)
stream = RandStream("mt19937ar",Seed=seed);
cases = repmat(struct("id","","q0",[],"targets",[],"witness",[],"samplingAttempt",0,"routeSteps",0),count,1);
inside = @(p) all(p>=cfg.workspaceMin & p<=cfg.workspaceMax);
for k = 1:count
    for attempt = 1:1500
        q0 = cfg.startCenter+cfg.startSpread.*(2*rand(stream,7,1)-1);
        p0 = pandaPose(model,q0);
        joints = q0;
        points = p0;
        if inside(p0) && pandaSafety(model,q0)==""
            for j = 1:targets
                for candidate = 1:200
                    % Step from the last pose with a spread matched to the leg length.
                    spread = cfg.routeSpread*min(1,legs(2)/0.09);
                    q = joints(:,end)+spread.*(2*rand(stream,7,1)-1);
                    p = pandaPose(model,q);
                    distance = norm(p-points(:,end));
                    if distance>=legs(1) && distance<=legs(2) && inside(p) ...
                            && all(vecnorm(p-points)>=legs(1)) ...
                            && validSegment(model,cfg,joints(:,end),q)
                        joints(:,end+1) = q; %#ok<AGROW>
                        points(:,end+1) = p; %#ok<AGROW>
                        break
                    end
                end
            end
        end
        if size(joints,2)==targets+1
            break
        end
    end
    assert(size(joints,2)==targets+1,"Could not sample short route %d for seed %d",k,seed)
    pad = 4-targets;
    cases(k) = struct("id",compose("s%d-%d-%04d",targets,seed,k),"q0",q0, ...
        "targets",[repmat(p0,1,pad),points(:,2:end)], ...
        "witness",[repmat(q0,1,pad),joints],"samplingAttempt",attempt, ...
        "routeSteps",sum(ceil(max(abs(diff(joints,1,2))./cfg.maxIncrement,[],1))));
end
end
