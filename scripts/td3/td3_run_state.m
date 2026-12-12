function s = td3_run_state(runDir)
% Read state.json and add what the file itself cannot say: interrupted, stale, checkpoint age.
% A state.json that cannot be parsed, lacks a required field or has a bad date comes back as
% status "unreadable" with the reason, so one bad folder never breaks a run list.
arguments
    runDir (1,1) string
end
[~,id] = fileparts(runDir);
file = fullfile(runDir,"state.json");
if ~isfile(file)
    s = blank(id,"missing","No state.json yet");
    return
end
try
    s = jsondecode(fileread(file));
    need = ["runId","mode","name","status","globalSteps","budget","lastCheckpoint","startedAt","updatedAt"];
    gone = need(~isfield(s,need));
    assert(isempty(gone),"td3:state","missing field %s",strjoin(gone,", "))
    now_ = datetime("now");
    s.ageSeconds = seconds(now_-parseTime(s.updatedAt));
    s.stale = s.ageSeconds>120;
    if ~isfield(s,"pid") || isempty(s.pid)   % launcher's "starting" state: the id is in worker.pid
        s.pid = NaN;
        if isfile(fullfile(runDir,"worker.pid")), s.pid = str2double(strtrim(fileread(fullfile(runDir,"worker.pid")))); end
    end
    live = any(string(s.status)==["starting","running","stopping"]);
    s.interrupted = live && s.stale && ~td3ProcessAlive(s.pid);
    if s.interrupted
        s.fileStatus = s.status;
        s.status = 'interrupted';
        s.message = 'MATLAB stopped without finishing this run; resume from the latest checkpoint';
    end
    s.checkpointAgeSeconds = NaN;
    if isstruct(s.lastCheckpoint) && isfield(s.lastCheckpoint,"savedAt")
        s.checkpointAgeSeconds = seconds(now_-parseTime(s.lastCheckpoint.savedAt));
    end
catch err
    s = blank(id,"unreadable","state.json cannot be used: "+err.message);
    return
end
s.stopFile = isfile(fullfile(runDir,"STOP_REQUEST"));
s.hasPolicy = isfile(fullfile(runDir,"policy.mat"));
end

function s = blank(id,status,message)
s = struct("schema","td3-state/1","runId",id,"status",status,"stale",false, ...
    "interrupted",false,"checkpointAgeSeconds",NaN,"message",message);
end

function t = parseTime(text)
assert(~isempty(regexp(char(text),'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}$',"once")),"td3:state","bad date %s",string(text))
t = datetime(text,InputFormat="yyyy-MM-dd'T'HH:mm:ss");
assert(~isnat(t),"td3:state","bad date %s",string(text))
end
