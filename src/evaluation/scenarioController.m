function [controller,caseData,plan] = scenarioController(scenario,model,cfg,caseData,options)
% Share the real scripted drives between validation and random demonstrations.
arguments
    scenario (1,1) string {mustBeMember(scenario,["success","timeout","joint_limit","self_collision","random"])}
    model
    cfg
    caseData
    options.Stream = RandStream("mt19937ar",Seed=0)
    options.Noise (1,1) double {mustBeNonnegative,mustBeLessThanOrEqual(options.Noise,1)} = 0
    options.Hold (1,1) double {mustBeInteger,mustBePositive} = 5
    options.Joint (1,1) double {mustBeInteger,mustBeInRange(options.Joint,1,7)} = 1
    options.Direction (1,1) double {mustBeMember(options.Direction,[-1 1])} = 1
    options.Goal (7,1) double = zeros(7,1)
end

%% 1. Build a drive; the environment alone decides its outcome
plan = struct("actions",zeros(7,0),"goal",options.Goal,"travelSteps",0, ...
    "joint",options.Joint,"direction",options.Direction,"noise",options.Noise, ...
    "hold",options.Hold,"derivedReset",false);
switch scenario
    case "success"
        for k = 1:4
            delta = caseData.witness(:,k+1)-caseData.witness(:,k);
            steps = ceil(max(abs(delta)./cfg.maxIncrement));
            increment = delta/max(1,steps);
            weights = ones(1,steps);
            if options.Noise>0 && steps>0
                % Vary pacing on the same straight route, retaining the exact endpoint.
                moving = abs(increment)>0;
                slack = min(cfg.maxIncrement(moving)./abs(increment(moving))-1);
                amplitude = min(options.Noise,max(0,slack)/2);
                jitter = 2*rand(options.Stream,1,steps)-1;
                weights = weights+amplitude*(jitter-mean(jitter));
            end
            plan.actions = [plan.actions,increment*weights,zeros(7,cfg.holdSteps)]; %#ok<AGROW>
        end
        controller = @(~,state)queued(plan.actions,state);
    case "timeout"
        assert(options.Hold<cfg.holdSteps,"An interrupted hold must stop before completion")
        original = caseData.q0;
        low = original;
        high = caseData.witness(:,2);
        target = caseData.targets(:,1);
        for k = 1:40
            mid = (low+high)/2;
            if norm(pandaPose(model,mid)-target)>0.0195
                low = mid;
            else
                high = mid;
            end
        end
        caseData.q0 = high;
        caseData.witness(:,1) = high;
        offset = original-high;
        count = max(1,ceil(max(abs(offset)./cfg.maxIncrement)));
        plan.actions = [zeros(7,options.Hold),repmat(offset/count,1,count)];
        plan.derivedReset = true;
        controller = @(~,state)queued(plan.actions,state);
    case "joint_limit"
        plan.actions = zeros(7,1);
        plan.actions(options.Joint) = options.Direction*cfg.maxIncrement(options.Joint);
        controller = @(~,~)plan.actions;
    case "self_collision"
        assert(pandaSafety(model,plan.goal)=="self_collision","Expected a real colliding goal")
        plan.travelSteps = ceil(max(abs(plan.goal-caseData.q0)./cfg.maxIncrement));
        assert(plan.travelSteps<=cfg.maxSteps,"Collision goal cannot be reached before timeout")
        controller = @(~,state)(plan.goal-state.q)/max(1,plan.travelSteps-state.steps);
    case "random"
        controller = @(~,~)cfg.maxIncrement.*(2*rand(options.Stream,7,1)-1);
end
end

function delta = queued(actions,state)
% Finished queues hold still; timeout and success remain task decisions.
if state.steps<size(actions,2)
    delta = actions(:,state.steps+1);
else
    delta = zeros(7,1);
end
end
