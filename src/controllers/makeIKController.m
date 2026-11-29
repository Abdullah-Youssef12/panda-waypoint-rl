function controller = makeIKController(model)
% Move toward the active target using position-only inverse kinematics.

%% Set up the position-only baseline
% Position-only Robotics System Toolbox baseline.
solver = inverseKinematics(RigidBodyTree=model.tree);
% Disable random restarts so this baseline is reproducible.
solver.SolverParameters.AllowRandomRestart = false;
controller = @action;

    function dq = action(~,state)
        if norm(state.targets(:,state.active)-state.position)<=0.005
            dq = zeros(7,1);
            return
        end
        goal = eye(4);
        goal(1:3,4) = state.targets(:,state.active);
        q = solver(model.frame,goal,[0 0 0 1 1 1],[state.q; model.gripper]);
        dq = q(1:7)-state.q;
    end
end
