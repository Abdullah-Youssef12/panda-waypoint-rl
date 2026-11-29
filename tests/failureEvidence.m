function checks = failureEvidence(model,cfg,caseData,fixtures,folder)
% Record full episodes that reach a joint limit and a real self-collision.
% Both use an unchanged valid reset and the same rollout as every controller.

%% 1. Rotate joint 1 steadily until a candidate exceeds its upper limit
[controller,~,plan] = scenarioController("joint_limit",model,cfg,caseData);
jointAction = plan.actions;
[jointResult,jointTrace] = rolloutCase(controller,model,cfg,caseData);
checkFailure(jointResult,jointTrace,"joint_limit")

%% 2. Approach the collision candidate found by checkTransactions
goal = fixtures.collisionCandidate;
[controller,~,plan] = scenarioController("self_collision",model,cfg,caseData,Goal=goal);
travelSteps = plan.travelSteps;
[collisionResult,collisionTrace] = rolloutCase(controller,model,cfg,caseData);
checkFailure(collisionResult,collisionTrace,"self_collision")

%% 3. Save CSV/MAT evidence only; no plots, frames or video
writetable(jointTrace,fullfile(folder,"joint-limit.csv"))
writetable(collisionTrace,fullfile(folder,"self-collision.csv"))
summary = table(["joint_limit";"self_collision"], ...
    [height(jointTrace);height(collisionTrace)], ...
    [jointTrace.Reward(end);collisionTrace.Reward(end)], ...
    [jointResult.Termination;collisionResult.Termination], ...
    VariableNames=["Demo","TerminalStep","TerminalReward","Termination"]);
writetable(summary,fullfile(folder,"failure-summary.csv"))
save(fullfile(folder,"failure-cases.mat"),"caseData","cfg","jointAction","goal", ...
    "travelSteps","jointResult","collisionResult")
checks = table(["DEMO-joint-limit";"DEMO-self-collision"],["PASS";"PASS"], ...
    compose("%s: step %d, reward %g; unsafe candidate rejected", ...
    summary.Termination,summary.TerminalStep,summary.TerminalReward), ...
    VariableNames=["TestId","Status","Evidence"]);

    function checkFailure(result,trace,reason)
        assert(result.Termination==reason && trace.Done(end)==1 ...
            && trace.Reward(end)==-cfg.reward.failure,"Demo ended for the wrong reason")
        assert(height(trace)>1 && all(trace.Done(1:end-1)==0), ...
            "Failure demo must be a full multi-step episode")
        assert(all(trace{end,compose("Increment%d",1:7)}==0), ...
            "A rejected candidate must apply no increment")
        assert(isequal(trace{end,compose("Q%d",1:7)}, ...
            trace{end-1,compose("Q%d",1:7)}),"Rejected candidate changed the accepted pose")
        candidate = trace{end,compose("Candidate%d",1:7)}';
        assert(pandaSafety(model,candidate)==reason,"Terminal candidate has the wrong safety failure")
    end
end
