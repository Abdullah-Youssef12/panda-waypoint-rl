function folder = checkAgentInterfaces(cfg)
% Check SAC and TD3 networks and action sizes without training them.

%% 1. Build the shared environment and agents
model = pandaModel(cfg);
% Overlapping targets are an interface fixture, not a sampled benchmark case.
c = struct("id","interface-fixture","q0",cfg.startCenter, ...
    "targets",repmat(pandaPose(model,cfg.startCenter),1,4), ...
    "witness",repmat(cfg.startCenter,1,5));
env = makeWaypointEnv(model,cfg,@()c);
assert(isequal(getObservationInfo(env).Dimension,[20 1]));
assert(isequal(getActionInfo(env).Dimension,[7 1]));
sac = makeSAC(env,cfg,model); td3 = makeTD3(env,cfg,model);
folder = makeRunFolder("agent-interfaces");
agents = {sac,td3}; names = ["SAC","TD3"];
networks = struct;

%% 2. Verify actor and twin-critic networks
for j = 1:2
    actor = getActor(agents{j});
    critics = getCritic(agents{j});
    assert(numel(critics)==2,"Expected twin critics")
    functions = [{actor},num2cell(critics(:)')];
    for k = 1:3
        net = getModel(functions{k});
        widths = []; reluCount = 0;
        for layer = net.Layers'
            if isa(layer,"nnet.cnn.layer.FullyConnectedLayer")
                widths(end+1) = layer.OutputSize; %#ok<AGROW>
            elseif isa(layer,"nnet.cnn.layer.LeakyReLULayer")
                reluCount = reluCount+1;
            end
        end
        disp(names(j)); disp(widths); disp(reluCount);
        assert(numel(widths)>=3 && all(widths(1:2)==cfg.hiddenUnits) && reluCount==2, ...
            "Expected two 128-unit leaky ReLU hidden layers")
        networks.(names(j)+string(k)) = struct("fullyConnectedWidths",widths,"reluCount",reluCount);
    end
    action = getAction(actor,{zeros(20,1)});
    assert(isequal(size(action{1}),[7 1]) && all(isfinite(action{1})));
end

%% 3. Record the interface without learning updates
writeRunMetadata(folder,struct("matlab",version,"networks",networks, ...
    "observationSize",20,"actionSize",7,"trainingUpdates",0, ...
    "fixture","Controlled overlapping targets used only for interface validation"));
disp(folder)
end
