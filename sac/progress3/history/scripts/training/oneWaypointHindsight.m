function [relabeled,evidence] = oneWaypointHindsight(recorded,model,cfg)
% Rescore actual safe one-waypoint trajectories against a position they reached.
% No new actions or simulator transitions are generated.
arguments
    recorded (:,1) struct
    model (1,1) struct
    cfg (1,1) struct
end
assert(cfg.curriculumWaypoints==1)
legRange = cfg.segmentRange(2,:);
if isfield(cfg,"stageOneTrainingRange")
    legRange = cfg.stageOneTrainingRange;
end
starts = find(arrayfun(@(e) abs(double(e.Observation{1}(13))-1)<1e-7,recorded));
episodes = cell(numel(starts),1);
direction = strings(numel(starts),1);
distance = NaN(numel(starts),1);
axisNames = ["+X","-X";"+Y","-Y"];
for k = 1:numel(starts)
    first = starts(k);
    if k<numel(starts)
        last = starts(k+1)-1;
    else
        last = numel(recorded);
    end
    episode = recorded(first:last);
    if ~logical(episode(end).IsDone)
        continue
    end
    % Remove rejected collision/joint-limit steps. The preceding path is safe.
    if double(episode(end).Reward)==-cfg.reward.failure
        episode(end) = [];
    end
    if numel(episode)<=cfg.holdSteps
        continue
    end
    obs = double(cell2mat([episode.Observation]));
    next = double(cell2mat([episode.NextObservation]));
    q = [obs(1:7,1),next(1:7,:)];
    tcp = zeros(3,size(q,2));
    for n = 1:size(q,2)
        tcp(:,n) = pandaPose(model,q(:,n));
    end
    for anchor = size(tcp,2):-5:cfg.holdSteps+1
        goal = tcp(:,anchor);
        offset = goal-tcp(:,1);
        leg = norm(offset);
        [dominant,axis] = max(abs(offset(1:2)));
        if leg<=cfg.positionTolerance || leg<legRange(1) || leg>legRange(2) || dominant<0.5*leg ...
                || any(goal<cfg.workspaceMin | goal>cfg.workspaceMax)
            continue
        end
        errors = vecnorm(goal-tcp);
        inside = errors(1:end-1)<=cfg.positionTolerance & errors(2:end)<=cfg.positionTolerance;
        dwell = zeros(size(inside));
        for n = 1:numel(inside)
            if inside(n)
                dwell(n) = 1;
                if n>1
                    dwell(n) = dwell(n)+dwell(n-1);
                end
            end
        end
        success = find(dwell==cfg.holdSteps,1);
        if isempty(success)
            continue
        end
        obs(8:10,:) = goal-tcp(:,1:end-1);
        next(8:10,:) = goal-tcp(:,2:end);
        obs(12,:) = [0 dwell(1:end-1)]/cfg.holdSteps;
        next(12,:) = dwell/cfg.holdSteps;
        change = sum((next(14:20,:)-obs(14:20,:)).^2,1);
        w = cfg.reward;
        reward = w.progressPerMetre*(errors(1:end-1)-errors(2:end)) + w.hold*inside ...
            -w.actionChange*change-w.stepCost;
        reward(success) = reward(success)+w.waypoint+w.success;
        result = episode(1:success);
        for n = 1:success
            result(n).Observation = {obs(:,n)};
            result(n).NextObservation = {next(:,n)};
            result(n).Reward = reward(n);
            result(n).IsDone = n==success;
        end
        episodes{k} = result;
        direction(k) = axisNames(axis,1+(offset(axis)<0));
        distance(k) = leg;
        break
    end
end
accepted = ~cellfun(@isempty,episodes);
relabeled = vertcat(episodes{accepted});
evidence = table(starts(accepted),direction(accepted),distance(accepted), ...
    cellfun(@numel,episodes(accepted)),VariableNames=["OriginalStartIndex","Direction","FirstLegM","Transitions"]);
end
