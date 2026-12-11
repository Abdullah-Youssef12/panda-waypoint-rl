function out = td3ApplyOverrides(agent,overrides)
% Apply approved TD3-only option overrides. With no arguments, list the allowed keys.
% Units: noise standard deviations and limits are in rad (the action unit).
setters = struct( ...
    "ExplorationStd",@(a,v) setNoise(a,"ExplorationModel","StandardDeviation",v), ...
    "ExplorationStdMin",@(a,v) setNoise(a,"ExplorationModel","StandardDeviationMin",v), ...
    "ExplorationStdDecay",@(a,v) setNoise(a,"ExplorationModel","StandardDeviationDecayRate",v), ...
    "TargetSmoothStd",@(a,v) setNoise(a,"TargetPolicySmoothModel","StandardDeviation",v), ...
    "TargetSmoothStdMin",@(a,v) setNoise(a,"TargetPolicySmoothModel","StandardDeviationMin",v), ...
    "TargetSmoothLimit",@(a,v) setLimit(a,v), ...
    "ActorLearnRate",@(a,v) setRate(a,"ActorOptimizerOptions",v), ...
    "CriticLearnRate",@(a,v) setRate(a,"CriticOptimizerOptions",v), ...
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
keys = string(fieldnames(overrides)).';
for key = [keys(contains(keys,"Min")) keys(~contains(keys,"Min"))]   % minimums first, so a small std is not compared with the default minimum
    value = overrides.(key);
    validateattributes(value,{'double'},{'scalar','real','finite'},"td3ApplyOverrides",key)
    setters.(key)(agent,value);
end
out = agent;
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

function setRate(agent,field,value)
options = agent.AgentOptions;
[options.(field).LearnRate] = deal(value);   % CriticOptimizerOptions is 1x2, one per critic
agent.AgentOptions = options;
end

function setOption(agent,field,value)
options = agent.AgentOptions;
options.(field) = value;
agent.AgentOptions = options;
end
