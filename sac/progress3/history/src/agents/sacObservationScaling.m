function scaling = sacObservationScaling(model,cfg)
% Fixed affine input scaling. Raw observations retain their meaning and units.
% Use the geometric mean of the tolerance and each workspace span so a
% tolerance-sized error stays visible while typical movement remains order one.
workspaceSpan = cfg.workspaceMax-cfg.workspaceMin;
scaling = struct("center",[(model.lower+model.upper)/2; zeros(3,1); 2.5; 0.5; 0.5; zeros(7,1)], ...
    "scale",[(model.upper-model.lower)/2; sqrt(cfg.positionTolerance.*workspaceSpan); ...
    1.5; 0.5; 0.5; cfg.maxIncrement]);
assert(all(isfinite(scaling.scale) & scaling.scale>0))
end
