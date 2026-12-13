function [v,text] = td3Variant(v)
% Resolve and check a TD3-only run variant (run 4, docs/td3/TUNING.md §9). Every switch lives in
% src/td3 or scripts/td3: the shared env, config, reward, SAC, IK and safety checks are untouched.
% An empty struct (the default, runs 1-3) switches everything off, so those runs train exactly as before.
%   inputScale     true: a fixed per-input observation scale inside the actor and both critics
%                  (td3ObservationScale, td3MakeAgent)
%   actionScale    true: the agent acts in -1..+1 and the TD3 env wrapper multiplies by cfg.maxIncrement
%                  (0.01 rad). Noise overrides are then in these units, not rad
%   stage1Pool     0: stage 1 uses its one shared case (31-001). N: stage 1 draws every episode from N
%                  cases of seed 31 with the stage-1 geometry (sampleCases stage 2 settings, training seed only)
%   shortEpisodes  [p1 p2]: share of training episodes that start at waypoint 4 (one left) and at
%                  waypoint 3 (two left), from the case's own safe witness pose; the rest run the full route
%   timeFloor      0: off. f: the agent sees the time-remaining input (observation 13) as max(value,f),
%                  in training and evaluation alike; the real timeout is unchanged
%   actionFilter   alpha in (0,1]: blend policy increment in rad with previous applied increment;
%                  1: off. Training and evaluation, before the shared clip and safety check
%   hideIndex      true: the agent sees the waypoint-number input (observation 11) as 1 always, so the
%                  policy is "reach the current point" and chains any number of points (Waypoints tab)
%   limitBarrier   [0 0]: off. [k m]: training reward minus td3LimitBarrier(q) (k per joint at its stop,
%                  0 beyond m rad inside it). Training only; episodes.csv keeps the shared env return
arguments
    v (1,1) struct = struct()
end
d = struct("inputScale",false,"actionScale",false,"stage1Pool",0,"shortEpisodes",[0 0],"timeFloor",0,"limitBarrier",[0 0],"actionFilter",1,"hideIndex",false);
bad = setdiff(fieldnames(v),fieldnames(d));
assert(isempty(bad),"td3:spec","Unknown variant field(s): %s. Allowed: %s", ...
    strjoin(bad,", "),strjoin(fieldnames(d),", "))
for f = string(fieldnames(v)).'
    d.(f) = v.(f);
end
d.shortEpisodes = reshape(double(d.shortEpisodes),1,[]);   % run.json gives a column
d.limitBarrier = reshape(double(d.limitBarrier),1,[]);
v = d;
v.inputScale = logical(v.inputScale); v.actionScale = logical(v.actionScale); v.hideIndex = logical(v.hideIndex);
validateattributes(v.inputScale,{'logical'},{'scalar'},"td3Variant","inputScale")
validateattributes(v.actionScale,{'logical'},{'scalar'},"td3Variant","actionScale")
validateattributes(v.hideIndex,{'logical'},{'scalar'},"td3Variant","hideIndex")
validateattributes(v.stage1Pool,{'double'},{'scalar','integer','>=',0,'<=',5000},"td3Variant","stage1Pool")
validateattributes(v.shortEpisodes,{'double'},{'numel',2,'>=',0,'<=',1},"td3Variant","shortEpisodes")
assert(sum(v.shortEpisodes)<=0.5,"td3:spec","Short episodes must stay a minority (at most 0.5 in all)")
validateattributes(v.timeFloor,{'double'},{'scalar','>=',0,'<',1},"td3Variant","timeFloor")
validateattributes(v.actionFilter,{'double'},{'scalar','real','finite','>',0,'<=',1},"td3Variant","actionFilter")
validateattributes(v.limitBarrier,{'double'},{'numel',2,'finite','>=',0},"td3Variant","limitBarrier")
assert(v.limitBarrier(1)==0 || (v.limitBarrier(2)>0 && v.limitBarrier(2)<=0.5),"td3:spec","limitBarrier margin must be in (0, 0.5] rad")

parts = strings(1,0);
if v.inputScale, parts(end+1) = "input scale"; end
if v.actionScale, parts(end+1) = "actions -1..+1 x 0.01 rad"; end
if v.stage1Pool>0, parts(end+1) = "stage 1 pool of "+v.stage1Pool+" seed-31 cases"; end
if any(v.shortEpisodes>0)
    parts(end+1) = sprintf("short episodes %.0f%% one-waypoint, %.0f%% two-waypoint",100*v.shortEpisodes);
end
if v.timeFloor>0, parts(end+1) = "time input >= "+v.timeFloor; end
if v.limitBarrier(1)>0, parts(end+1) = sprintf("joint-limit barrier %g within %g rad",v.limitBarrier); end
if v.actionFilter<1, parts(end+1) = "action filter alpha "+v.actionFilter; end
if v.hideIndex, parts(end+1) = "waypoint number hidden"; end
text = "off";
if ~isempty(parts), text = join(parts,", "); end
end
