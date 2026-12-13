function agent = makeSAC(env,cfg,leakyActor,observationScaling,fixedEntropyWeight,leakyCritics)
% Create SAC with the shared observation, action and network sizes.
arguments
    env
    cfg (1,1) struct
    leakyActor (1,1) logical = false
    observationScaling (1,1) struct = struct()
    fixedEntropyWeight (1,1) double = NaN
    leakyCritics (1,1) logical = false
end

%% Create the agent
init = rlAgentInitializationOptions(NumHiddenUnit=cfg.hiddenUnits);
if isnan(fixedEntropyWeight)
    agent = rlSACAgent(getObservationInfo(env),getActionInfo(env),init);
else
    % R2024b requires a live optimizer for continuous SAC even at fixed weight.
    % A positive rate below single precision keeps the weight effectively fixed.
    options = rlSACAgentOptions;
    options.EntropyWeightOptions = EntropyWeightOptions(EntropyWeight=fixedEntropyWeight,LearnRate=1e-12);
    agent = rlSACAgent(getObservationInfo(env),getActionInfo(env),init,options);
end
if leakyActor || ~isempty(fieldnames(observationScaling))
    % Give inactive actor units a gradient without changing the hidden widths.
    actor = getActor(agent);
    net = getModel(actor);
    if leakyActor
        net = replaceRelu(net);
    end
    if ~isempty(fieldnames(observationScaling))
        net = scaleObservationInput(net,observationScaling);
    end
    agent = setActor(agent,setModel(actor,net));
end
if leakyCritics || ~isempty(fieldnames(observationScaling))
    critics = getCritic(agent);
    for k = 1:numel(critics)
        net = getModel(critics(k));
        if leakyCritics
            net = replaceRelu(net);
        end
        if ~isempty(fieldnames(observationScaling))
            net = scaleObservationInput(net,observationScaling);
        end
        critics(k) = setModel(critics(k),net);
    end
    agent = setCritic(agent,critics);
end
% Keep experience across curriculum stages instead of restarting learning.
agent.AgentOptions.ResetExperienceBufferBeforeTraining = false;
end

function net = replaceRelu(net)
for layer = net.Layers.'
    if isa(layer,"nnet.cnn.layer.ReLULayer")
        net = replaceLayer(net,layer.Name,leakyReluLayer(0.01,Name=layer.Name));
    end
end
if ~net.Initialized
    net = initialize(net);
end
end

function net = scaleObservationInput(net,scaling)
% Store the affine transform in the saved network so training and replay agree.
layers = net.Layers;
match = arrayfun(@(layer) isa(layer,"nnet.cnn.layer.FeatureInputLayer") ...
    && layer.InputSize==numel(scaling.center),layers);
assert(nnz(match)==1,"Expected exactly one observation input layer.")
input = layers(match);
replacement = featureInputLayer(input.InputSize,Name=input.Name,Normalization="zscore", ...
    Mean=scaling.center.',StandardDeviation=scaling.scale.');
net = replaceLayer(net,input.Name,replacement);
if ~net.Initialized
    net = initialize(net);
end
end
