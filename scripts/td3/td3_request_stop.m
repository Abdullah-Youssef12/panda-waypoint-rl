function file = td3_request_stop(runDir)
% Ask a running TD3 run to stop at the next 20-step check. The file stays as a record.
arguments
    runDir (1,1) string
end
assert(isfile(fullfile(runDir,"state.json")),"td3:stop","Not a TD3 run folder: %s",runDir)
file = fullfile(runDir,"STOP_REQUEST");
if ~isfile(file)
    request = struct("requestedAt",string(datetime("now",Format="yyyy-MM-dd'T'HH:mm:ss")),"by","td3_request_stop");
    writelines(jsonencode(request),file)
end
end
