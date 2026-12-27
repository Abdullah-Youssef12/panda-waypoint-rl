function valid = validSegment(model,cfg,first,last)
% Check every increment-sized pose on a straight joint-space segment.
steps = max(1,ceil(max(abs(last-first)./cfg.maxIncrement)));
valid = true;
for k = 1:steps
    if pandaSafety(model,first + (last-first)*k/steps) ~= ""
        valid = false;
        return
    end
end
end
