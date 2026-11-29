function fig = plotRandomRuns(folder,options)
% Export separate reward/return plots and refresh the batch's outcome overlay.
arguments
    folder (1,1) string
    options.Show (1,1) logical = true
end

%% 1. Plot each completed run against simulated time
runs = readtable(fullfile(folder,"runs-log.csv"),TextType="string");
for k = 1:height(runs)
    trace = readtable(fullfile(folder,runs.RunId(k)+".csv"));
    time = trace.Step*runs.SimulatedSeconds(k)/runs.Steps(k);
    label = runs.RunId(k)+": "+runs.Scenario(k)+" -> "+runs.Termination(k);
    rewardPath = fullfile(folder,runs.RunId(k)+"-reward.png");
    returnPath = fullfile(folder,runs.RunId(k)+"-return.png");
    if ~isfile(rewardPath)
        exportPlot(time,trace.Reward,"Step reward",label,rewardPath)
    end
    if ~isfile(returnPath)
        exportPlot([0;time],[0;cumsum(trace.Reward)],"Cumulative return",label,returnPath)
    end
end

%% 2. Keep one visible total graph per session; colour by actual termination
fig = gobjects(0);
if options.Show
    candidates = findall(groot,Type="figure",Tag="RandomRunsTotal");
    for k = 1:numel(candidates)
        if isequal(getappdata(candidates(k),"RandomRunsFolder"),folder)
            fig = candidates(k);
            break
        end
    end
end
if isempty(fig)
    fig = figure(Name="Panda: random runs",Color="white",Theme="light", ...
        Visible="off",Position=[120 120 960 600],Tag="RandomRunsTotal");
    setappdata(fig,"RandomRunsFolder",folder)
end
cleanup = onCleanup(@()closeHidden(fig,options.Show));
clf(fig)
ax = axes(fig);
hold(ax,"on"); grid(ax,"on")
outcomes = ["success","timeout","joint_limit","self_collision"];
colours = [0.16 0.60 0.36; 0.80 0.51 0.08; 0.78 0.18 0.18; 0.53 0.29 0.72];
seen = false(1,4);
for k = 1:height(runs)
    trace = readtable(fullfile(folder,runs.RunId(k)+".csv"));
    time = trace.Step*runs.SimulatedSeconds(k)/runs.Steps(k);
    outcome = find(outcomes==runs.Termination(k),1);
    assert(~isempty(outcome),"Unknown task termination")
    line = plot(ax,[0;time],[0;cumsum(trace.Reward)],Color=colours(outcome,:), ...
        LineWidth=1.3,DisplayName=strrep(outcomes(outcome),"_"," "));
    if seen(outcome)
        line.HandleVisibility = "off";
    end
    seen(outcome) = true;
end
xlabel(ax,"Simulated time (s)"); ylabel(ax,"Cumulative return")
title(ax,sprintf("%d runs: colour shows actual termination",height(runs)))
legend(ax,"show",Location="best")
exportgraphics(fig,fullfile(folder,"total-return.png"))
if options.Show
    fig.Visible = "on";
    figure(fig)
end
end

function exportPlot(time,value,label,titleText,path)
% One plot per image keeps the saved graphs readable on their own.
fig = figure(Visible="off",Color="white",Theme="light",Position=[120 120 960 600]);
cleanup = onCleanup(@()close(fig));
ax = axes(fig);
plot(ax,time,value,LineWidth=1.3)
grid(ax,"on")
xlabel(ax,"Simulated time (s)"); ylabel(ax,label)
title(ax,titleText,Interpreter="none")
exportgraphics(fig,path)
end

function closeHidden(fig,show)
if ~show && isgraphics(fig)
    close(fig)
end
end
