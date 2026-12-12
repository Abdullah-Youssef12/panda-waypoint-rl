function agent = td3MakeAgent(env,cfg,v,model)
% The TD3 agent for variant v (td3Variant). Without inputScale it is makeTD3 itself. With inputScale it
% is the same agent (makeTD3: width cfg.hiddenUnits, R2026a default layout and initial weights for the
% current RNG) with one fixed scalingLayer, obs./td3ObservationScale, between the observation input
% and the first layer of the actor and of both critics. The scale has no learnable parameters.
% The caller sets the RNG first, as for makeTD3.
agent = makeTD3(env,cfg);
if ~v.inputScale
    return
end
scale = td3ObservationScale(model,cfg);
actor = getActor(agent);
actor = setModel(actor,addScale(getModel(actor),scale));
critics = getCritic(agent);
for k = 1:numel(critics)
    critics(k) = setModel(critics(k),addScale(getModel(critics(k)),scale));
end
% A new agent from the edited actor and critics, so the target networks are copies of them.
opts = agent.AgentOptions;
agent = rlTD3Agent(actor,critics,opts);
agent.AgentOptions.ResetExperienceBufferBeforeTraining = false;   % as makeTD3
end

function net = addScale(net,scale)
% Insert obs./scale right after the 20-value observation input.
inputs = net.Layers(arrayfun(@(l) isa(l,"nnet.cnn.layer.FeatureInputLayer") && l.InputSize==numel(scale),net.Layers));
assert(isscalar(inputs),"td3:scale","Expected one %d-value observation input",numel(scale))
from = string(inputs.Name);
to = string(net.Connections.Destination(string(net.Connections.Source)==from));
assert(isscalar(to),"td3:scale","Expected the observation input to feed one layer")
net = disconnectLayers(net,from,to);
net = addLayers(net,scalingLayer(Name="obsScale",Scale=reshape(1./scale,[],1)));
net = connectLayers(net,from,"obsScale");
net = connectLayers(net,"obsScale",to);
net = initialize(net);
end
