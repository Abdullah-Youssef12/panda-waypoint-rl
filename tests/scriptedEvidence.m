function scriptedEvidence(model,cfg,caseData,folder)
actions = zeros(7,0);
for k = 1:4
    delta = caseData.witness(:,k+1)-caseData.witness(:,k);
    steps = ceil(max(abs(delta)./cfg.maxIncrement));
    actions = [actions,repmat(delta/steps,1,steps),zeros(7,cfg.holdSteps)]; %#ok<AGROW>
end
[success,complete] = rolloutCase(@(~,s)queued(actions,s),model,cfg,caseData);
assert(success.Success && success.Waypoints==4 && complete.Done(end)==1, ...
    "Scripted trajectory did not complete all holds")
assert(isequal(unique(complete.ActiveWaypoint,"stable"),(1:4).'), ...
    "Wrong waypoint order")

original = caseData;
caseData.targets(:,1) = pandaPose(model,caseData.q0);
offset = original.witness(:,2)-caseData.q0;
count = ceil(max(abs(offset)./cfg.maxIncrement));
actions = [zeros(7,5),repmat(offset/count,1,count)];
[timeout,interrupted] = rolloutCase(@(~,s)queued(actions,s),model,cfg,caseData);
assert(interrupted.Dwell(5)==5 && timeout.Waypoints==0 ...
    && any(interrupted.Dwell(6:end)==0 & interrupted.ErrorM(6:end)>cfg.positionTolerance) ...
    && timeout.Termination=="timeout","Dwell-reset trajectory did not behave as expected")

writeTrace(complete,folder,"ordered-success")
writeTrace(interrupted,folder,"interrupted-hold")
save(fullfile(folder,"scripted-cases.mat"),"original","caseData")
end

function delta = queued(actions,state)
if state.steps<size(actions,2)
    delta = actions(:,state.steps+1);
else
    delta = zeros(7,1);
end
end

function writeTrace(trace,folder,label)
writetable(trace,fullfile(folder,label+".csv"))
fig = figure(Visible="off");
tiledlayout(3,1)
nexttile
plot(trace.Step,trace.Reward)
ylabel("Reward")
title(label)
nexttile
stairs(trace.Step,trace.Dwell)
ylabel("Dwell steps")
nexttile
stairs(trace.Step,trace.Done)
ylabel("Terminated")
xlabel("Step")
ylim([0 1.1])
exportgraphics(fig,fullfile(folder,label+".png"))
close(fig)
end
