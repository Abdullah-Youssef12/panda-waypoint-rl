function [rewardGap,observationGap] = validateHindsightEpisode(episode,original,model,cfg,actionScale)
initial = episode(1).Observation{1};
q = double(initial(1:7));
start = pandaPose(model,q);
target = start+initial(8:10);
assert(all(target>=cfg.workspaceMin & target<=cfg.workspaceMax) && norm(target-start)>cfg.positionTolerance)
% Initialize the state through reset. The actual archived actions below certify
% reachability to the new target, so no straight-line witness is assumed.
fixture = struct("q0",q,"targets",start,"witness",[q q],"id","hindsight-validation");
[~,state] = taskReset(model,fixture,cfg);
state.targets = target;
state.error = norm(target-start);
rewardGap = 0;
observationGap = 0;
for k = 1:numel(episode)
    assert(isequal(episode(k).Action,original(k).Action),"Hindsight altered an archived action.")
    before = taskObservation(state,cfg);
    [obs,reward,done,state] = taskStep(actionScale.*episode(k).Action{1},state,model,cfg);
    rewardGap = max(rewardGap,abs(reward-episode(k).Reward));
    observationGap = max([observationGap;abs(before-episode(k).Observation{1}); ...
        abs(obs-episode(k).NextObservation{1})]);
    assert(done==episode(k).IsDone && done==(k==numel(episode)),"Relabeled termination changed on replay.")
end
assert(state.reason=="success" && state.dwell==cfg.holdSteps && state.completed==1)
assert(rewardGap<1e-4 && observationGap<1e-5,"Relabeled transition differs from taskStep.")
end
