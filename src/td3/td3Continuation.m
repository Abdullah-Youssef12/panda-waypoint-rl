function [kind,notes] = td3Continuation(ck,spec,cfg,td3Digest)
% How a run may continue from checkpoint ck. td3_train and td3_preflight both use this rule.
% cfg: this run's effective config (reward overrides applied); td3Digest: today's TD3 code digest.
%   "resume"            stage-end checkpoint, same settings, config and TD3 code. Counters, curriculum
%                       and RNG carry on; the next stage starts a new train() call, as it does in an
%                       uninterrupted run. Matched the uninterrupted run within 5e-8 in the Gate 2
%                       short-defaults check only: not proven for every configuration.
%   "continue-nonexact" same settings and config, but a mid-stage or stop checkpoint (or changed TD3
%                       code). Counters carry on, but train() restarts inside the stage, so the learning
%                       process differs from an uninterrupted run (Gate 2: weight gap 0.166).
%   "warm-start"        anything else: weights, buffer and optimiser carry on; counters restart at
%                       stage 1 and the agent options are rebuilt from the defaults plus spec.overrides.
% A reward change is refused: the buffer holds transitions scored with the parent's reward. A legacy
% checkpoint (no stored config) is compared through its run.json reward, and refused if there is none.
if ~isfield(ck.spec,"rewardOverrides"), ck.spec.rewardOverrides = struct(); end
hasConfig = isfield(ck,"configuration");
if hasConfig
    parentReward = ck.configuration.reward;
elseif isfield(ck,"parentReward") && ~isempty(ck.parentReward)   % legacy: from its run.json (td3LoadCheckpoint)
    parentReward = ck.parentReward;
else
    error("td3:resume","Checkpoint %s records no reward (neither the checkpoint nor its run.json), so " + ...
        "its buffer's reward is unknown. Start a fresh run",ck.id)
end
rewardChanged = ~isequal(ck.spec.rewardOverrides,spec.rewardOverrides) || ~isequal(parentReward,cfg.reward);
if rewardChanged
    error("td3:resume","Checkpoint %s was trained with another reward; its buffer would mix two " + ...
        "objectives. Start a fresh run for a reward change",ck.id)
end
% A variant change is refused too: the buffer's actions and observations are in the parent's units.
if ~isfield(ck.spec,"variant"), ck.spec.variant = struct(); end
if ~isequal(td3Variant(ck.spec.variant),td3Variant(spec.variant))
    error("td3:resume","Checkpoint %s was trained with another TD3 variant (%s, now %s); its buffer " + ...
        "holds other action or observation units. Start a fresh run",ck.id, ...
        variantText(ck.spec.variant),variantText(spec.variant))
end
notes = strings(1,0);
same =all(arrayfun(@(k) isequal(ck.spec.(k),spec.(k)),["mode","budget","overrides"]));
if ~same, notes(end+1) = "mode, budget or overrides differ from "+ck.runId; end
if ~hasConfig
    notes(end+1) = "the checkpoint does not record its config (made before 12 Dec 2026); its reward " + ...
        "was checked against its run.json";
elseif ~isequal(ck.configuration,cfg)
    notes(end+1) = "the shared config differs from the checkpoint's";
end
if ~same || ~hasConfig || ~isequal(ck.configuration,cfg)
    kind = "warm-start";
    return
end
boundary = ck.stageUsed(ck.stage)>=ck.stageBudget(ck.stage);
assert(~(boundary && ck.stage==3),"td3:resume","Checkpoint %s is the end of training: nothing to resume",ck.id)
sameCode = isfield(ck,"td3Digest") && string(ck.td3Digest)==string(td3Digest);
if ~boundary, notes(end+1) = "mid-stage or stop checkpoint: train() restarts inside stage "+ck.stage; end
if ~sameCode, notes(end+1) = "the TD3 code differs from the checkpoint's (or was not recorded)"; end
kind = ternary(boundary && sameCode,"resume","continue-nonexact");
end

function t = variantText(v)
[~,t] = td3Variant(v);
end

function out = ternary(c,a,b)
if c, out = a; else, out = b; end
end
