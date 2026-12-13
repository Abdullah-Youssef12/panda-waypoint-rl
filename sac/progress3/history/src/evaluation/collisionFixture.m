function [safe,colliding,deep] = collisionFixture(model,cfg,q0,stream)
% Locate a real collision boundary using the same search as the safety checks.

%% 1. Draw an in-limit colliding configuration
found = false;
for k = 1:2000
    colliding = model.lower+(model.upper-model.lower).*rand(stream,7,1);
    if pandaSafety(model,colliding)=="self_collision"
        found = true;
        break
    end
end
assert(found,"Could not locate real collision fixture")
deep = colliding;

%% 2. Narrow the boundary from the supplied safe start
safe = q0;
for k = 1:30
    mid = (safe+colliding)/2;
    if pandaSafety(model,mid)==""
        safe = mid;
    else
        colliding = mid;
    end
end
assert(all(abs(colliding-safe)<=cfg.maxIncrement) && pandaSafety(model,safe)=="");
end
