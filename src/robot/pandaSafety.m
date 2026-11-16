function reason = pandaSafety(model,q)
reason = "";
if any(~isfinite(q) | q < model.lower | q > model.upper)
    reason = "joint_limit";
elseif checkCollision(model.tree,[q; model.gripper],SkippedSelfCollisions=model.collisionSkips)
    reason = "self_collision";
end
end
