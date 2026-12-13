function row = oneWaypointProgress(errors,holdEvents,completed,tolerance)
% An arrival endpoint can count as a reach before any full interval is held.
firstReach = find(errors<=tolerance,1);
reached = ~isempty(firstReach);
if ~reached
    firstReach = NaN;
end
edges = diff([0;double(holdEvents(:));0]);
longest = max([0;find(edges==-1)-find(edges==1)]);
row = table(reached,firstReach,longest,logical(completed),min(errors), ...
    VariableNames=["Reached","FirstReachStep","LongestHoldSteps","HoldCompleted","ClosestErrorM"]);
end
