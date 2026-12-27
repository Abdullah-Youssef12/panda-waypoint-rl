function approximator = shapeNetwork(approximator,scaling)
% Apply the shared input scaling and leaky ReLU to one actor or critic.
% The transform is stored in the network, so training, targets and evaluation agree.
net = getModel(approximator);
for layer = net.Layers.'
    if isa(layer,"nnet.cnn.layer.ReLULayer")
        net = replaceLayer(net,layer.Name,leakyReluLayer(0.01,Name=layer.Name));
    end
end
layers = net.Layers;
match = arrayfun(@(l) isa(l,"nnet.cnn.layer.FeatureInputLayer") && l.InputSize==numel(scaling.center),layers);
assert(nnz(match)==1,"Expected exactly one observation input layer")
name = layers(match).Name;
net = replaceLayer(net,name,featureInputLayer(numel(scaling.center),Name=name, ...
    Normalization="zscore",Mean=scaling.center.',StandardDeviation=scaling.scale.'));
if ~net.Initialized
    net = initialize(net);
end
approximator = setModel(approximator,net);
end
