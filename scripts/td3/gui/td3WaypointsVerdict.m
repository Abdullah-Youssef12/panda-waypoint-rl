function text = td3WaypointsVerdict(result,runId)
% Waypoints tab outcome line, from td3Playground's result and the run that drove it.
% Safety stops (shared taskStep: joint_limit, self_collision) are named, never shown as a timeout.
arguments
    result (1,1) struct
    runId (1,1) string = ""
end
switch result.reason
    case "success",        why = "It made it.";
    case "timeout",        why = "It ran out of time (20 s for each group of 4).";
    case "joint_limit",    why = "The safety check stopped it: the next move would pass a joint limit.";
    case "self_collision", why = "The safety check stopped it: the next move would make the arm hit itself.";
    otherwise,             why = "It stopped: "+result.reason+".";
end
text = "Reached "+result.reached+" of "+result.placed+" waypoints. "+why+ ...
    sprintf(" %.1f s, final distance %.0f mm.",result.seconds,1000*result.finalErrorM);
if runId~="", text = runId+": "+text; end
end
