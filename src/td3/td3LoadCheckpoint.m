function [agent,checkpoint,folder] = td3LoadCheckpoint(source)
% Load one promoted checkpoint and refuse anything partial, corrupt or built on other shared code.
% source: a checkpoint folder (…/checkpoints/ckpt-0001234) or a run folder (its latest checkpoint).
source = string(source);
if isfile(fullfile(source,"checkpoints","manifest.json"))
    m = jsondecode(fileread(fullfile(source,"checkpoints","manifest.json")));
    source = fullfile(source,"checkpoints",string(m.latest));
end
folder = source;
[~,id] = fileparts(folder);
assert(~endsWith(folder,".partial") && startsWith(id,"ckpt-"),"td3:checkpoint", ...
    "Not a promoted checkpoint folder: %s",folder)
file = fullfile(folder,"agent.mat");
assert(isfile(file) && isfile(fullfile(folder,"checkpoint.json")),"td3:checkpoint", ...
    "Checkpoint %s is incomplete (agent.mat or checkpoint.json missing)",id)
try
    saved = load(file,"agent","checkpoint");
catch err
    error("td3:checkpoint","Checkpoint %s cannot be read: %s",id,err.message)
end
assert(isfield(saved,"agent") && isa(saved.agent,"rl.agent.rlTD3Agent") && isfield(saved,"checkpoint"), ...
    "td3:checkpoint","Checkpoint %s does not hold a TD3 agent",id)
agent = saved.agent; checkpoint = saved.checkpoint;
entry = jsondecode(fileread(fullfile(folder,"checkpoint.json")));
assert(entry.verified && string(entry.id)==string(id) && string(checkpoint.id)==string(id), ...
    "td3:checkpoint","Checkpoint %s does not match its record",id)
here = sharedSourceFingerprint;
assert(string(checkpoint.sharedSource)==here,"td3:checkpoint", ...
    "Checkpoint %s was made with different shared task code (%s, now %s)",id, ...
    extractBefore(string(checkpoint.sharedSource),13),extractBefore(here,13))
obs = getObservationInfo(agent); act = getActionInfo(agent);
assert(isequal(obs.Dimension,[20 1]) && isequal(act.Dimension,[7 1]),"td3:checkpoint", ...
    "Checkpoint %s has the wrong observation or action size",id)
if ~isfield(checkpoint,"configuration")   % made before 12 Dec: its own run.json may hold the reward
    checkpoint.parentReward = runRecordReward(fileparts(fileparts(folder)),checkpoint);
end
end

function reward = runRecordReward(runDir,ck)
% Effective reward of the run that wrote ck, from that run's run.json; [] if it cannot be established.
reward = [];
try
    r = jsondecode(fileread(fullfile(runDir,"run.json")));
    if string(r.runId)==string(ck.runId), reward = r.configuration.reward; end
catch
end
end
