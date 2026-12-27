function [controller,cfg,info] = appController(root,runId,checkpoint)
% The controller behind a choice in the header: a saved greedy SAC or TD3 policy, or IK.
if runId=="ik"
    cfg = projectConfig;
    controller = makeIKController(pandaModel(cfg));
    info = struct("name","IK","method","ik","file","");
    return
end
folder = fullfile(root,"output",runId);
[cfg,method] = appRunConfig(folder);
file = fullfile(folder,"policies",checkpoint+".mat");
assert(isfile(file),"app:checkpoint","Choose a saved checkpoint for this run first.")
saved = load(file,"policy");
controller = frozenController(saved.policy,cfg);
info = struct("name",upper(method),"method",method,"file","output/"+runId+"/policies/"+checkpoint+".mat");
end
