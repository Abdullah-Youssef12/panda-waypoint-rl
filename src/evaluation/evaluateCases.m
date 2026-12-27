function [results,summary] = evaluateCases(controllers,names,model,cfg,cases,folder)
% Run each controller on the same cases and save traces and summary metrics.

%% 1. Run the same cases for every controller
rows = cell(numel(cases),numel(controllers));
for j = 1:numel(controllers)
    for k = 1:numel(cases)
        [row,trace] = rolloutCase(controllers{j},model,cfg,cases(k));
        row.Controller = names(j);
        rows{k,j} = row;
        writetable(trace,fullfile(folder,names(j)+"-"+cases(k).id+".csv"))
    end
end

%% 2. Aggregate each metric with sample standard deviation
results = vertcat(rows{:});
metrics = ["Success","Waypoints","Return","FinalErrorM","MeanErrorM","MaxErrorM", ...
    "JointLimit","Collision","MeanIncrementRad","MaxIncrementRad", ...
    "SquaredActionChangeRad2","SimulatedSeconds","WallSeconds","DecisionMs"];
tally = cell(numel(names),1);
for j = 1:numel(names)
    subset = results(results.Controller==names(j),:);
    % Average each controller separately; use sample SD across its episodes.
    values = double(subset{:,metrics});
    tally{j} = table(repmat(names(j),numel(metrics),1),metrics.',mean(values,1).', ...
        std(values,0,1).','VariableNames',["Controller","Metric","Mean","SD"]);
end
summary = vertcat(tally{:});
writetable(results,fullfile(folder,"episodes.csv"))
writetable(summary,fullfile(folder,"summary.csv"))

%% 3. Plot success, completion and final error
fig = figure(Visible="off",Color="white",Theme="light");
tiledlayout(1,3)
nexttile
bar(categorical(names,names),100*groupMean("Success"))
ylabel("Success (%)")
nexttile
bar(categorical(names,names),groupMean("Waypoints"))
ylabel("Waypoints completed")
nexttile
bar(categorical(names,names),groupMean("FinalErrorM"))
ylabel("Final active-goal error (m)")
exportgraphics(fig,fullfile(folder,"comparison.png"))
close(fig)

    function out = groupMean(metric)
        out = zeros(numel(names),1);
        for index = 1:numel(names)
            out(index) = mean(results{results.Controller==names(index),metric});
        end
    end
end
