function [controller,cfg] = loadApproach4
% From the handoff bundle. The controller accepts raw task observations.
root = fileparts(mfilename('fullpath'));
bundle = load(fullfile(root,"models","sac","step1500.mat"),"agent","metadata");
assert(bundle.metadata.gain==1.6 && bundle.metadata.transform=="timeAwareV1");
cfg = bundle.metadata.configuration;
greedy = frozenController(bundle.agent,cfg.maxIncrement);
controller = @(raw,state)greedy(timeAwareV1(raw,bundle.metadata.gain),state);
end
