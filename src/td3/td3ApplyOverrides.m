function out = td3ApplyOverrides(agent,overrides,fromDefaults)
% Apply approved TD3-only option overrides. With no arguments, list the allowed keys.
% fromDefaults = true (warm-start): every allowed key not in overrides goes back to its R2026a
% default (rlTD3AgentOptions), so a removed override does not stay active. Keys already at their
% target value are left untouched.
% Units: noise standard deviations and limits are in the agent's action unit: rad, or 0.01 rad per unit
% under spec.variant.actionScale (run 4), where run.json records the rad values (variant.noiseRad).
arguments
    agent = []
    overrides (1,1) struct = struct()
    fromDefaults (1,1) logical = false
end
setters = struct( ...
    "ExplorationStd",@(a,v) setNoise(a,"ExplorationModel","StandardDeviation",v), ...
    "ExplorationStdMin",@(a,v) setNoise(a,"ExplorationModel","StandardDeviationMin",v), ...
    "ExplorationStdDecay",@(a,v) setNoise(a,"ExplorationModel","StandardDeviationDecayRate",v), ...
    "TargetSmoothStd",@(a,v) setNoise(a,"TargetPolicySmoothModel","StandardDeviation",v), ...
    "TargetSmoothStdMin",@(a,v) setNoise(a,"TargetPolicySmoothModel","StandardDeviationMin",v), ...
    "TargetSmoothLimit",@(a,v) setLimit(a,v), ...
    "ActorLearnRate",@(a,v) setOptimizer(a,"ActorOptimizerOptions","LearnRate",v), ...
    "CriticLearnRate",@(a,v) setOptimizer(a,"CriticOptimizerOptions","LearnRate",v), ...
    "ActorL2Regularization",@(a,v) setOptimizer(a,"ActorOptimizerOptions","L2RegularizationFactor",v), ...
    "CriticL2Regularization",@(a,v) setOptimizer(a,"CriticOptimizerOptions","L2RegularizationFactor",v), ...
    "MiniBatchSize",@(a,v) setOption(a,"MiniBatchSize",v), ...
    "ExperienceBufferLength",@(a,v) setOption(a,"ExperienceBufferLength",v), ...
    "DiscountFactor",@(a,v) setOption(a,"DiscountFactor",v), ...
    "LearningFrequency",@(a,v) setOption(a,"LearningFrequency",v), ...
    "MaxMiniBatchPerEpoch",@(a,v) setOption(a,"MaxMiniBatchPerEpoch",v), ...
    "NumWarmStartSteps",@(a,v) setOption(a,"NumWarmStartSteps",v), ...
    "PolicyUpdateFrequency",@(a,v) setOption(a,"PolicyUpdateFrequency",v), ...
    "TargetUpdateFrequency",@(a,v) setOption(a,"TargetUpdateFrequency",v), ...
    "TargetSmoothFactor",@(a,v) setOption(a,"TargetSmoothFactor",v));
if nargin==0
    out = setters;
    return
end
if fromDefaults
    target = optionValues(rlTD3AgentOptions);
    for key = string(fieldnames(overrides)).'
        target.(key) = overrides.(key);
    end
    current = optionValues(agent.AgentOptions);
    keys = string(fieldnames(target)).';
    overrides = rmfield(target,keys(arrayfun(@(k) isequal(current.(k),target.(k)),keys)));
end
keys = string(fieldnames(overrides)).';
for key = [keys(contains(keys,"Min")) keys(~contains(keys,"Min"))]   % minimums first, so a small std is not compared with the default minimum
    value = overrides.(key);
    validateattributes(value,{'double'},{'scalar','real','finite'},"td3ApplyOverrides",key)
    setters.(key)(agent,value);
end
out = agent;
end

function v = optionValues(o)
% The value of every allowed key in an options object.
e = o.ExplorationModel; t = o.TargetPolicySmoothModel;
v = struct("ExplorationStd",e.StandardDeviation,"ExplorationStdMin",e.StandardDeviationMin, ...
    "ExplorationStdDecay",e.StandardDeviationDecayRate,"TargetSmoothStd",t.StandardDeviation, ...
    "TargetSmoothStdMin",t.StandardDeviationMin,"TargetSmoothLimit",t.UpperLimit, ...
    "ActorLearnRate",o.ActorOptimizerOptions(1).LearnRate,"CriticLearnRate",o.CriticOptimizerOptions(1).LearnRate, ...
    "ActorL2Regularization",o.ActorOptimizerOptions(1).L2RegularizationFactor, ...
    "CriticL2Regularization",o.CriticOptimizerOptions(1).L2RegularizationFactor);
for k = ["MiniBatchSize","ExperienceBufferLength","DiscountFactor","LearningFrequency", ...
        "MaxMiniBatchPerEpoch","NumWarmStartSteps","PolicyUpdateFrequency","TargetUpdateFrequency","TargetSmoothFactor"]
    v.(k) = o.(k);
end
end

function setNoise(agent,model,field,value)
options = agent.AgentOptions;
options.(model).(field) = value;
agent.AgentOptions = options;
end

function setLimit(agent,value)
options = agent.AgentOptions;
options.TargetPolicySmoothModel.LowerLimit = -abs(value);
options.TargetPolicySmoothModel.UpperLimit = abs(value);
agent.AgentOptions = options;
end

function setOptimizer(agent,field,prop,value)
options = agent.AgentOptions;
[options.(field).(prop)] = deal(value);   % CriticOptimizerOptions is 1x2, one per critic
agent.AgentOptions = options;
end

function setOption(agent,field,value)
options = agent.AgentOptions;
options.(field) = value;
agent.AgentOptions = options;
end
