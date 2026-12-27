function report = compare_controllers(folder)
% Audit one evaluation folder and write its paired comparison tables.

%% 1. Recount every hold from recorded tool positions, not from the logged counters
saved = load(fullfile(folder,"cases.mat"),"cases","cfg");
cfg = saved.cfg;
model = pandaModel(cfg);
rows = readtable(fullfile(folder,"episodes.csv"),TextType="string");
names = unique(rows.Controller,"stable");
n = numel(saved.cases);
assert(height(rows)==n*numel(names),"Missing trials")
for j = 1:height(rows)
    c = saved.cases(string({saved.cases.id})==rows.CaseId(j));
    trace = readtable(fullfile(folder,rows.Controller(j)+"-"+rows.CaseId(j)+".csv"));
    path = [pandaPose(model,c.q0),trace{:,["X","Y","Z"]}.'];
    active = 1; dwell = 0; holds = 0;
    for k = 1:height(trace)
        inside = vecnorm(path(:,k:k+1)-c.targets(:,active))<=cfg.positionTolerance;
        dwell = (dwell+1)*all(inside);
        if any(rows.Termination(j)==["joint_limit","self_collision"]) && k==height(trace)
            dwell = 0;   % a rejected move earns nothing
        end
        if dwell==cfg.holdSteps
            holds = holds+1; dwell = 0; active = min(4,active+1);
        end
    end
    assert(holds==rows.Waypoints(j) && (holds==4)==logical(rows.Success(j)), ...
        "Hold recount differs for %s %s",rows.Controller(j),rows.CaseId(j))
    steps = trace{:,compose("Increment%d",1:7)};
    assert(max(abs(steps),[],"all")<=cfg.maxIncrement(1)+1e-12,"Increment limit exceeded")
end

%% 2. Success with Wilson 95% intervals
z = 1.959964;
success = zeros(n,numel(names));
for j = 1:numel(names)
    success(:,j) = rows.Success(rows.Controller==names(j));
end
wins = sum(success,1).';
p = wins/n;
mid = (p+z^2/(2*n))/(1+z^2/n);
half = z*sqrt(p.*(1-p)/n+z^2/(4*n^2))/(1+z^2/n);
report.success = table(names,wins,repmat(n,numel(names),1),100*(mid-half),100*(mid+half), ...
    VariableNames=["Controller","Successes","Trials","WilsonLowPct","WilsonHighPct"]);

%% 3. Paired differences with exact McNemar and bootstrap intervals
[second,first] = find(tril(true(numel(names)),-1));   % none for a single controller
pairs = [first,second];
metrics = ["FinalErrorM","MeanErrorM","SquaredActionChangeRad2","MeanIncrementRad", ...
    "MaxIncrementRad","SimulatedSeconds","DecisionMs"];
common = all(success,2);
stream = RandStream("mt19937ar",Seed=1);
parts = {};
for j = 1:size(pairs,1)
    a = rows(rows.Controller==names(pairs(j,1)),:);
    b = rows(rows.Controller==names(pairs(j,2)),:);
    assert(isequal(a.CaseId,b.CaseId),"Routes are not paired")
    onlyA = sum(a.Success & ~b.Success); onlyB = sum(~a.Success & b.Success);
    m = onlyA+onlyB;
    mcnemar = 1;
    if m>0
        mcnemar = min(1,2*sum(arrayfun(@(i)nchoosek(m,i),0:min(onlyA,onlyB)))*0.5^m);
    end
    for metric = metrics
        for scope = ["all","common"]
            d = a.(metric)-b.(metric);
            if scope=="common", d = d(common); end
            if isempty(d), continue, end
            boot = sort(mean(d(randi(stream,numel(d),numel(d),10000)),1));
            parts{end+1} = table(names(pairs(j,1))+" - "+names(pairs(j,2)),metric,scope,numel(d), ...
                mean(d),boot(250),boot(9750),mcnemar,VariableNames=["Pair","Metric","Routes","N", ...
                "MeanDifference","Low95","High95","McNemarP"]); %#ok<AGROW>
        end
    end
end
if ~isempty(parts)
    report.paired = vertcat(parts{:});
    writetable(report.paired,fullfile(folder,"paired.csv"))
end
writetable(report.success,fullfile(folder,"success.csv"))
fprintf("Audited %d trials: holds, limits and pairing agree.\n",height(rows))
disp(report.success)
end
