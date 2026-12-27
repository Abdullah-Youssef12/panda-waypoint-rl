function jobs = appJobs(output,runId)
% Background training started from the app. Each job folder holds its settings, process id and log.
arguments
    output (1,1) string
    runId string = strings(0,1)
end
jobs = struct("folder",{},"draft",{},"pid",{},"alive",{},"runId",{},"stopAsked",{},"error",{});
folders = dir(fullfile(output,"app-jobs","job-*"));
for k = 1:numel(folders)
    folder = string(fullfile(folders(k).folder,folders(k).name));
    if ~isfile(fullfile(folder,"draft.json")), continue; end
    draft = jsondecode(fileread(fullfile(folder,"draft.json")));
    run = readText(fullfile(folder,"run.txt"));
    if ~isempty(runId) && run~=runId, continue; end
    pid = str2double(readText(fullfile(folder,"pid.txt")));
    finished = isfile(fullfile(folder,"finished.txt"));
    jobs(end+1) = struct("folder",folder,"draft",draft,"pid",pid, ...
        "alive",~finished && appProcessAlive(pid),"runId",run, ...
        "stopAsked",isfile(fullfile(folder,"stop.txt")),"error",readText(fullfile(folder,"error.txt"))); %#ok<AGROW>
end
end

function text = readText(file)
text = "";
if isfile(file), text = strip(string(fileread(file))); end
end
