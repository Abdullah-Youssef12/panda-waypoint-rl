function reason = pandaSafety(model,q)
% Reject joint-limit violations before testing self-collision.

%% Check the proposed pose before accepting movement
reason = "";
% Test limits first: joint-limit rejection takes priority over collision rejection.
if any(~isfinite(q) | q < model.lower | q > model.upper)
    reason = "joint_limit";
elseif checkCollision(model.tree,[q; model.gripper],SkippedSelfCollisions=model.collisionSkips)
    reason = "self_collision";
end
end
