function data = appTrainData(detail)
% Display calculations from complete saved rows; never substitute zeros for gaps.
e = detail.episodes; data = struct('summary',{detail.summary},'window',table(),'windowSize',0);
data.graphs = struct('name',{},'x',{},'y',{},'labels',{},'units',{});
data.note = "Training attempts include exploration. Frozen tests are separate in Evaluate & Export.";
if isempty(e), return; end
n = height(e); first = max(1,n-19); w = e(first:end,:); data.windowSize = height(w);
eligible = isfinite(w.Truncated) & w.Truncated==0 & ~ismissing(string(w.Outcome));
count = sum(eligible); success = sum(string(w.Outcome(eligible))=="success");
rate = "Unavailable"; if count>0, rate = compose('%.1f%% (%d/%d)',100*success/count,success,count); end
rows = {'Training success, last 20 recorded episodes',char(rate); ...
    'Administrative truncations in that window',char(string(sum(w.Truncated~=0 & isfinite(w.Truncated)))); ...
    'Window size (including truncations)',char(string(height(w)))};
data.note = data.note+newline+"Window: latest "+height(w)+" of "+n+ ...
    " recorded episodes. Success denominator excludes administrative truncations and missing outcomes.";
if ismember('Waypoints',w.Properties.VariableNames)
    rows(end+1,:) = {'Mean targets reached per attempt (including truncations)',char(number(mean(w.Waypoints,'omitnan')))};
end
if ismember('StartWaypoint',w.Properties.VariableNames)
    starts = unique(w.StartWaypoint(isfinite(w.StartWaypoint)));
    data.window = table('Size',[0 4],'VariableTypes',{'double','double','double','double'}, ...
        'VariableNames',{'StartWaypoint','RecordedAttempts','EligibleAttempts','SuccessRate'});
    for start = starts.'
        mask = w.StartWaypoint==start; valid = mask & eligible;
        value = NaN; if any(valid), value = mean(string(w.Outcome(valid))=="success"); end
        data.window(end+1,:) = {start,sum(mask),sum(valid),value};
    end
    data.note = data.note+newline+"Starts in this window: W"+strjoin(string(starts),", W")+ ...
        ". A short episode succeeds after its remaining targets; target counts exclude skipped targets. Start breakdown: "+ ...
        strjoin(compose('W%d: %d/%d eligible successes',data.window.StartWaypoint, ...
        round(data.window.SuccessRate.*data.window.EligibleAttempts),data.window.EligibleAttempts),'; ');
else
    data.note = data.note+newline+"Starting waypoints were not recorded; full-route equivalence is unverified.";
end
x = e.GlobalStep; eligible = isfinite(e.Truncated) & e.Truncated==0 & ~ismissing(string(e.Outcome));
s = nan(n,1); s(eligible) = double(string(e.Outcome(eligible))=="success");
add("Return",x,e.Return,"Episode return","Reward sum");
add("Success",x,100*movmean(s,[19 0],'omitnan'),"Training success, trailing 20 attempts","% of nontruncated outcomes");
if ismember('Waypoints',e.Properties.VariableNames)
    add("Waypoints",x,movmean(e.Waypoints,[19 0],'omitnan'),"Mean targets reached, trailing 20 attempts","Targets / attempt");
end
outcomes = string(e.Outcome); types = unique(outcomes(~ismissing(outcomes) & outcomes~="success"),'stable');
failures = zeros(n,numel(types));
for k = 1:numel(types), failures(:,k) = movsum(double(outcomes==types(k)),[19 0]); end
if ~isempty(types), add("Failures",x,failures,types,"Count / trailing 20 attempts (including truncations)"); end
if all(ismember({'Steps','WallSeconds'},e.Properties.VariableNames))
    steps = e.Steps; seconds = e.WallSeconds; bad = ~isfinite(steps) | ~isfinite(seconds) | seconds<=0 | steps<0;
    steps(bad) = NaN; seconds(bad) = NaN;
    speed = movsum(steps,[19 0],'omitnan')./movsum(seconds,[19 0],'omitnan');
    speed(movsum(double(~bad),[19 0])==0) = NaN;
    add("Speed",x,speed,"Recorded steps / recorded episode wall time, trailing 20","Steps / wall second");
    rows(end+1,:) = {'Recorded throughput, trailing 20 attempts (valid timed rows)',char(number(speed(end))+" steps / wall s")};
end
if ismember('FinalErrorM',e.Properties.VariableNames), add("Final error",x,e.FinalErrorM,"Final target error","m"); end
if ismember('SquaredActionChange',e.Properties.VariableNames)
    add("Smoothness",x,movmean(e.SquaredActionChange./max(1,e.Steps),[19 0]),"Mean squared action change, trailing 20 attempts","rad² per step (lower is smoother)");
end
data.summary = [detail.summary; rows];

    function add(name,x,y,labels,units)
        data.graphs(end+1) = struct('name',name,'x',x,'y',y,'labels',labels,'units',units);
    end
end

function text = number(value)
text = "Unavailable"; if isfinite(value), text = compose('%.4g',value); end
end
