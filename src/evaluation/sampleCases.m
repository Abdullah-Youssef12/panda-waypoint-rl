function cases = sampleCases(model,cfg,seed,count,stage)
% Sample four ordered targets with a checked joint-space route between them.
% Draw joint-space witnesses and verify the route with FK. Policies see XYZ only.

%% 1. Reuse one case for the first curriculum stage
% Stage 1 deliberately repeats one easy route before later case variation.
if stage==1
    countRequested = count;
    count = 1;
end

%% 2. Sample targets and check the whole route
stream = RandStream("mt19937ar",Seed=seed);
cases = repmat(struct("id","","q0",[],"targets",[],"witness",[],"samplingAttempt",0,"routeSteps",0),count,1);
for k = 1:count
    accepted = false;
    for attempt = 1:1500
        q0 = cfg.startCenter + cfg.startSpread.*(2*rand(stream,7,1)-1);
        if pandaSafety(model,q0)~=""
            continue
        end
        joints = q0;
        positions = pandaPose(model,q0);
        for j = 1:4
            found = false;
            for candidate = 1:80
                scale = 1 + 0.45*(stage==3);
                q = q0 + scale*cfg.routeSpread.*(2*rand(stream,7,1)-1);
                p = pandaPose(model,q);
                distance = norm(p-positions(:,end));
                if distance < cfg.segmentRange(stage,1) || distance > cfg.segmentRange(stage,2) ...
                        || any(p<cfg.workspaceMin | p>cfg.workspaceMax) ...
                        || any(vecnorm(p-positions)<cfg.segmentRange(stage,1)) ...
                        || ~validSegment(model,cfg,joints(:,end),q)
                    continue
                end
                joints(:,end+1) = q; %#ok<AGROW>
                positions(:,end+1) = p; %#ok<AGROW>
                found = true;
                break
            end
            if ~found
                break
            end
        end
        routeSteps = sum(ceil(max(abs(diff(joints,1,2))./cfg.maxIncrement,[],1)));
        if size(joints,2)==5 && routeSteps+4*cfg.holdSteps<=cfg.maxSteps ...
                && all(positions(:,1)>=cfg.workspaceMin & positions(:,1)<=cfg.workspaceMax)
            accepted = true;
            break
        end
    end
    assert(accepted,"Could not sample a safe route for seed %d, case %d",seed,k)
    cases(k) = struct("id",compose("%d-%03d",seed,k),"q0",q0, ...
        "targets",positions(:,2:end),"witness",joints, ...
        "samplingAttempt",attempt,"routeSteps",routeSteps);
end
if stage==1
    cases = repmat(cases,countRequested,1);
end
end

function valid = validSegment(model,cfg,first,last)
steps = max(1,ceil(max(abs(last-first)./cfg.maxIncrement)));
valid = true;
for k = 1:steps
    if pandaSafety(model,first + (last-first)*k/steps) ~= ""
        valid = false;
        return
    end
end
end
