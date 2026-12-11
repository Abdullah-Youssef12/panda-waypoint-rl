function s = td3_run_state(runDir)
% Read state.json and add what the file itself cannot say: interrupted, stale, checkpoint age.
arguments
    runDir (1,1) string
end
file = fullfile(runDir,"state.json");
if ~isfile(file)
    [~,id] = fileparts(runDir);
    s = struct("schema","td3-state/1","runId",id,"status","missing","stale",false, ...
        "interrupted",false,"checkpointAgeSeconds",NaN,"message","No state.json yet");
    return
end
try
    s = jsondecode(fileread(file));
catch err
    [~,id] = fileparts(runDir);
    s = struct("schema","td3-state/1","runId",id,"status","unreadable","stale",false, ...
        "interrupted",false,"checkpointAgeSeconds",NaN,"message","state.json cannot be read: "+err.message);
    return
end
now_ = datetime("now");
age = seconds(now_-datetime(s.updatedAt,InputFormat="yyyy-MM-dd'T'HH:mm:ss"));
s.ageSeconds = age;
s.stale = age>120;
live = any(string(s.status)==["starting","running","stopping"]);
s.interrupted = live && s.stale && ~td3ProcessAlive(s.pid);
if s.interrupted
    s.fileStatus = s.status;
    s.status = 'interrupted';
    s.message = 'MATLAB stopped without finishing this run; resume from the latest checkpoint';
end
s.checkpointAgeSeconds = NaN;
if isstruct(s.lastCheckpoint) && isfield(s.lastCheckpoint,"savedAt")
    s.checkpointAgeSeconds = seconds(now_-datetime(s.lastCheckpoint.savedAt,InputFormat="yyyy-MM-dd'T'HH:mm:ss"));
end
s.stopFile = isfile(fullfile(runDir,"STOP_REQUEST"));
s.hasPolicy = isfile(fullfile(runDir,"policy.mat"));
end
