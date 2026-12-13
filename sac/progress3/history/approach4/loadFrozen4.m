function [controller,cfg]=loadFrozen4
% From the review root. Pass the raw taskObservation and state to controller.
root="output/approach4-v1";
choice=readtable(root+"/selected.csv");
bundle=load(root+"/step"+choice.Steps+".mat","agent","metadata");
assert(bundle.metadata.transform=="timeAwareV1" && bundle.metadata.gain==1.6)
cfg=bundle.metadata.configuration;
bundle.agent.UseExplorationPolicy=false;
greedy=frozenController(bundle.agent,cfg.maxIncrement);
controller=@(raw,state)greedy(timeAwareV1(raw,bundle.metadata.gain),state);
end
