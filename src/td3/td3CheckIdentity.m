function id = td3CheckIdentity(run)
% Refuse to measure a run on a changed task. run: the decoded run.json.
% Its config (with its own reward overrides) and shared-source hash must match today's.
% Returns the run's and today's TD3 code digests for the record (a difference is recorded, not refused).
cfg = projectConfig;
if isfield(run,"rewardOverrides") && isstruct(run.rewardOverrides)
    for key = string(fieldnames(run.rewardOverrides)).'
        cfg.reward.(key) = run.rewardOverrides.(key);
    end
end
assert(isfield(run,"configuration"),"td3:identity","run.json of %s records no configuration",run.runId)
a = jsondecode(jsonencode(run.configuration)); b = jsondecode(jsonencode(cfg));   % same JSON round trip
keys = union(fieldnames(a),fieldnames(b));
differ = keys(~cellfun(@(k) isfield(a,k) && isfield(b,k) && isequaln(a.(k),b.(k)),keys));
assert(isempty(differ),"td3:identity","Run %s was trained on another config (%s differ from today's)", ...
    run.runId,strjoin(differ,", "))
here = sharedSourceFingerprint;
assert(isfield(run,"sharedSource") && string(run.sharedSource)==here,"td3:identity", ...
    "Run %s was trained with other shared task code",run.runId)
runDigest = "not recorded";
if isfield(run,"source") && isfield(run.source,"td3Digest"), runDigest = string(run.source.td3Digest); end
now_ = td3SourceSnapshot("").td3Digest;
id = struct("config","matches","sharedSource","matches","runTd3Digest",runDigest, ...
    "currentTd3Digest",now_,"td3CodeChanged",runDigest~=now_);
end
