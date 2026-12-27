function result = appCompareTests(keyA,keyB)
% Compare two saved tests. A key is "folder|controller". The note says whether the routes really match.
result = struct("rows",{cell(0,3)},"matched",false,"note","Choose one saved test for each run.");
if keyA=="" || keyB=="", return; end
try
    a = readTest(keyA); b = readTest(keyB);
    show = @(f){char(f(a.rows)),char(f(b.rows))};
    mm = @(v)compose("%.1f mm",1000*v);
    result.rows = [ ...
        {'Routes completed'},show(@(r)sum(r.Success)+" / "+height(r)); ...
        {'Waypoints held'},show(@(r)sum(r.Waypoints)+" / "+4*height(r)); ...
        {'Unsafe endings'},show(@(r)string(sum(r.JointLimit+r.Collision))); ...
        {'Failures'},show(@failures); ...
        {'Mean final error'},show(@(r)mm(mean(r.FinalErrorM))); ...
        {'Median final error'},show(@(r)mm(median(r.FinalErrorM))); ...
        {'Mean error to active waypoint'},show(@(r)mm(mean(r.MeanErrorM))); ...
        {'Mean simulated time'},show(@(r)compose("%.2f s",mean(r.SimulatedSeconds))); ...
        {'Squared action change (lower is smoother)'},show(@(r)compose("%.4f rad²",mean(r.SquaredActionChangeRad2))); ...
        {'Computer time per decision'},show(@(r)compose("%.2f ms",mean(r.DecisionMs)))];
    sameRoutes = isequal(sort(a.rows.CaseId),sort(b.rows.CaseId)) && isequaln(a.cases,b.cases);
    sameRules = isequaln(a.cfg,b.cfg) && a.info.sharedSource==b.info.sharedSource;
    result.matched = sameRoutes && sameRules;
    if result.matched
        result.note = "Fair comparison: same "+height(a.rows)+" routes, settings and simulation code.";
        if a.info.seed==301, result.note = result.note+" These are the final reported routes."; end
    elseif sameRoutes
        result.note = "Same routes, but the settings or simulation code differ. Compare with care.";
    else
        result.note = "Different routes, so this is not a fair comparison. Choose tests with the same seed.";
    end
catch problem
    result.note = "These tests cannot be compared: "+string(problem.message);
end
end

function test = readTest(key)
folder = extractBefore(key,"|");
test.info = appTestInfo(folder);
rows = readtable(fullfile(folder,"episodes.csv"),TextType="string");
test.rows = rows(rows.Controller==extractAfter(key,"|"),:);
saved = load(fullfile(folder,"cases.mat"),"cases","cfg");
test.cases = saved.cases;
test.cfg = rmfield(saved.cfg,"approved");   % permission to open the final routes, not a setting
end

function text = failures(rows)
kinds = rows.Termination(rows.Success==0);
text = "none";
if ~isempty(kinds)
    names = unique(kinds);
    text = strjoin(arrayfun(@(k)replace(k,"_"," ")+": "+sum(kinds==k),names),", ");
end
end
