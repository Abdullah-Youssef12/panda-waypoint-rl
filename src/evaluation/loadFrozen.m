function [controller,info] = loadFrozen(policyFile,cfg)
% Load one saved greedy policy and the record of the run that produced it.
saved = load(policyFile,"policy","globalStep","method");
folder = fileparts(fileparts(policyFile));
run = load(fullfile(folder,"run.mat"),"metadata");
trained = run.metadata.configuration;
% Approval can be granted after training. Every other setting must match.
assert(isequal(rmfield(trained,"approved"),rmfield(cfg,"approved")), ...
    "This policy was trained with different settings: %s",policyFile)
assert(run.metadata.sharedSource==sharedSourceFingerprint, ...
    "Shared source changed after this policy was trained: %s",policyFile)
controller = frozenController(saved.policy,cfg);
info = struct("method",saved.method,"globalStep",saved.globalStep,"file",policyFile, ...
    "sha256",fileHash(policyFile),"metadata",run.metadata);
end
