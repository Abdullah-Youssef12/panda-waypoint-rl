function [controller,report] = makeIKController(model)
% Move toward the active target using position-only inverse kinematics.
% REPORT() returns solver counts, so unsolved or rejected solutions stay visible.

%% Set up the position-only baseline
% Position-only Robotics System Toolbox baseline.
solver = inverseKinematics(RigidBodyTree=model.tree);
% Disable random restarts so this baseline is reproducible.
solver.SolverParameters.AllowRandomRestart = false;
counts = struct("solves",0,"notConverged",0,"rejected",0,"insideStop",0);
controller = @action;
report = @currentCounts;

    function out = currentCounts
        out = counts;
    end

    function dq = action(~,state)
        dq = zeros(7,1);
        if norm(state.targets(:,state.active)-state.position)<=0.005
            counts.insideStop = counts.insideStop+1;
            return
        end
        goal = eye(4);
        goal(1:3,4) = state.targets(:,state.active);
        [q,info] = solver(model.frame,goal,[0 0 0 1 1 1],[state.q; model.gripper]);
        counts.solves = counts.solves+1;
        counts.notConverged = counts.notConverged+(string(info.Status)~="success");
        if any(~isfinite(q(1:7)))
            % Hold position rather than send an invalid command.
            counts.rejected = counts.rejected+1;
            return
        end
        % taskStep clips this request to the same per-joint limit as both agents.
        dq = q(1:7)-state.q;
    end
end
