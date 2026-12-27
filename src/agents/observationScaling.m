function scaling = observationScaling(model,cfg)
% Fixed input scaling used by both agents: network input = (value-center)/scale.
% The environment, reward and replay keep physical units.
scaling = struct("center",[(model.lower+model.upper)/2; zeros(3,1); 2.5; 0.5; 0.5; zeros(7,1)], ...
    "scale",[(model.upper-model.lower)/2; cfg.learner.xyzScale*ones(3,1); 1.5; 0.5; 0.5; cfg.maxIncrement]);
assert(numel(scaling.scale)==20 && all(isfinite(scaling.scale) & scaling.scale>0))
end
