cd('D:/University/Selected Topics in Robotics and AI MCT464/Reinforcement Learning Project/panda-waypoint-rl'); startup;
% Ahmed's rule (docs/td3/TUNING.md section 1, committed def80de before v2 results).
v1 = "output/td3-dev-20261212-010204-655";
d = dir("output/td3-dev-*"); v2 = "";
for k = 1:numel(d)
    f = fullfile(d(k).folder,d(k).name,"run.json");
    if isfile(f) && jsondecode(fileread(f)).name=="dev-tuned-v2-reward", v2 = string(fullfile(d(k).folder,d(k).name)); end
end
assert(v2~="" && jsondecode(fileread(fullfile(v2,"state.json"))).status=="completed","v2 not completed")
m = @(dir) metrics(readtable(fullfile(dir,"episodes.csv"),TextType="string"));
a = m(v1); b = m(v2);
fprintf("RULE v1 waypoints=%d medianMinErrS3=%.4f violations=%d | v2 waypoints=%d medianMinErrS3=%.4f violations=%d\n", ...
    a.wp,a.medErr,a.viol,b.wp,b.medErr,b.viol);
if a.wp~=b.wp, pickV2 = b.wp>a.wp; why = "rule 1, waypoints";
elseif a.wp==0, pickV2 = true; why = "rule 4, neither run reached a waypoint";
elseif a.medErr~=b.medErr, pickV2 = b.medErr<a.medErr; why = "rule 2, stage-3 median min-error";
else, pickV2 = b.viol<=a.viol; why = "rule 3, violations";
end
% Rule 4 is checked before 2 only when both runs have 0 waypoints, as written in TUNING.md.
choice = ternary(pickV2,"v2","v1"); fprintf("CHOICE %s (%s)\n",choice,why);
src = load(fullfile(ternary(pickV2,v2,v1),"spec.mat")).spec;
if ~isfield(src,"rewardOverrides"), src.rewardOverrides = struct(); end   % v1 spec predates the field
spec = td3RunSpec("dev",name="p3-td3-300k-"+choice,budget=300000,checkpointEvery=10000,traceEvery=20, ...
    overrides=src.overrides,rewardOverrides=src.rewardOverrides, ...
    approvalNote="Ahmed: 'Yes, start it' (12 Dec 2026, via Helios): Progress 3 TD3 run, dev-tuned-v1 agent settings, reward chosen by the TUNING.md rule ("+choice+")");
disp(spec.overrides); disp(spec.rewardOverrides)
assert(spec.resumeFrom=="","fresh run only (Nyx S1)")
disp(td3_preflight(spec))
runDir = td3_launch(spec); fprintf("LAUNCHED300K %s\n",runDir);
for t = 1:36   % up to 6 min: the worker must start and write run.json with the source digest
    pause(10); s = jsondecode(fileread(fullfile(runDir,"state.json")));
    if isfile(fullfile(runDir,"run.json")) || s.status=="failed", break, end
end
fprintf("WORKER %s %s\n",s.status,s.message)
r = jsondecode(fileread(fullfile(runDir,"run.json")));
fprintf("SOURCE td3Digest=%s git=%s dirty=%d reward=%s\n",r.source.td3Digest,r.source.gitCommit,r.source.gitDirty,jsonencode(r.configuration.reward));

function s = metrics(e)
s.wp = sum(e.Waypoints);
s.medErr = median(e.MinErrorM(e.Stage==3));
s.viol = sum(e.Outcome=="joint_limit" | e.Outcome=="self_collision");
end
function out = ternary(c,a,b)
if c, out = a; else, out = b; end
end
