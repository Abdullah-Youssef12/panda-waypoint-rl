function report = checkTD3LegacyReward(runDir)
% Nyx recheck S1: a checkpoint without a stored config (made before 12 Dec) must have its reward
% established from its own run.json, or be refused. runDir: a run whose checkpoints predate stored
% configs (default: 300k run 1, trained with the v2 reward 50/10).
arguments
    runDir (1,1) string = fullfile(fileparts(fileparts(fileparts(mfilename("fullpath")))), ...
        "output","td3-dev-20261212-014624-317")
end
[~,ck] = td3LoadCheckpoint(runDir);
assert(~isfield(ck,"configuration"),"Not a legacy checkpoint: it stores its config")
run = jsondecode(fileread(fullfile(runDir,"run.json")));
report.recovered = isequal(ck.parentReward,run.configuration.reward);
assert(report.recovered,"The reward was not taken from the run's own run.json")

spec = ck.spec; cfg = projectConfig;
for key = string(fieldnames(spec.rewardOverrides)).', cfg.reward.(key) = spec.rewardOverrides.(key); end
report.sameRewardKind = td3Continuation(ck,spec,cfg,"");
assert(report.sameRewardKind=="warm-start","Same reward should continue as warm-start")

changed = cfg; changed.reward.hold = changed.reward.hold + 0.01;   % projectConfig reward changed since
report.refusedChangedShared = refuses(@() td3Continuation(ck,spec,changed,""));
noReward = ck; noReward.parentReward = [];
report.refusedUnknown = refuses(@() td3Continuation(noReward,spec,cfg,""));
noReward = rmfield(ck,"parentReward");
report.refusedNoField = refuses(@() td3Continuation(noReward,spec,cfg,""));

% A run.json from another run must not be trusted: copy one checkpoint under a mismatched record.
fake = string(tempname);
cleanup = onCleanup(@() rmdir(fake,"s"));
src = fullfile(runDir,"checkpoints",ck.id);
mkdir(fullfile(fake,"checkpoints")); copyfile(src,fullfile(fake,"checkpoints",ck.id));
run.runId = "td3-dev-other"; fid = fopen(fullfile(fake,"run.json"),"w"); fwrite(fid,jsonencode(run)); fclose(fid);
[~,other] = td3LoadCheckpoint(fullfile(fake,"checkpoints",ck.id));
report.mismatchedRunEmpty = isempty(other.parentReward);
report.refusedMismatchedRun = refuses(@() td3Continuation(other,spec,cfg,""));
assert(report.refusedChangedShared && report.refusedUnknown && report.refusedNoField && ...
    report.mismatchedRunEmpty && report.refusedMismatchedRun,"A legacy reward case was not refused")
disp(report)
end

function ok = refuses(f)
try
    f(); ok = false;
catch err
    ok = err.identifier=="td3:resume";
end
end
