function scriptedEvidence(model,cfg,caseData,folder)
% Save one ordered success and one interrupted hold using known safe routes.

%% 1. Follow the witness and hold at every target
actions = zeros(7,0);
for k = 1:4
    delta = caseData.witness(:,k+1)-caseData.witness(:,k);
    steps = ceil(max(abs(delta)./cfg.maxIncrement));
    actions = [actions,repmat(delta/max(1,steps),1,steps),zeros(7,cfg.holdSteps)]; %#ok<AGROW>
end
successActions = actions;
[success,complete] = rolloutCase(@(~,s)queued(actions,s),model,cfg,caseData);
assert(success.Success && success.Waypoints==4 && complete.Done(end)==1, ...
    "Scripted trajectory did not complete all holds")
assert(isequal(unique(complete.ActiveWaypoint,"stable"),(1:4).'), ...
    "Wrong waypoint order")


%% 2. Interrupt a hold and verify it resets
original = caseData;
% Put the start just inside W1 and depart along the already checked segment.
low = original.q0;
high = original.witness(:,2);
target = original.targets(:,1);
for k = 1:40
    mid = (low+high)/2;
    if norm(pandaPose(model,mid)-target)>0.0195
        low = mid;
    else
        high = mid;
    end
end
caseData.q0 = high;
caseData.witness(:,1) = high;
offset = original.q0-high;
count = max(1,ceil(max(abs(offset)./cfg.maxIncrement)));
actions = [zeros(7,5),repmat(offset/count,1,count)];
[timeout,interrupted] = rolloutCase(@(~,s)queued(actions,s),model,cfg,caseData);
assert(interrupted.Dwell(5)==5 && timeout.Waypoints==0 ...
    && any(interrupted.Dwell(6:end)==0 & interrupted.ErrorM(6:end)>cfg.positionTolerance) ...
    && timeout.Termination=="timeout","Dwell-reset trajectory did not behave as expected")


%% 3. Save both traces and the actions used
writeTrace(complete,folder,"ordered-success")
writeTrace(interrupted,folder,"interrupted-hold")
save(fullfile(folder,"scripted-cases.mat"),"original","caseData","actions","successActions")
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
fig = figure(Visible="off",Color="white",Theme="light",Position=[100 100 1200 1000]);
tiledlayout(5,1,TileSpacing="compact")
nexttile
plot(trace.Step,trace.ErrorM)
yline(0.02)
ylabel("Target error (m)")
title("Error measured to the target active before each step")
nexttile
stairs(trace.Step,trace.ActiveWaypoint)
ylabel("Active waypoint")
nexttile
plot(trace.Step,trace.Reward)
ylabel("Reward")
title(label)
nexttile
stairs(trace.Step,trace.Dwell)
hold on
plot(trace.Step(trace.WaypointEvent==1),10*ones(sum(trace.WaypointEvent),1),"o")
yline(10)
ylim([0 11])
ylabel("Dwell steps")
nexttile
stairs(trace.Step,trace.Done)
ylabel("Terminated")
xlabel("Step")
ylim([0 1.1])
exportgraphics(fig,fullfile(folder,label+".png"))
close(fig)
end
