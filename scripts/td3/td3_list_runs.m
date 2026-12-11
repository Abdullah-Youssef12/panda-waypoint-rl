function runs = td3_list_runs(root)
% Table of TD3 run folders under output/, newest first.
arguments
    root (1,1) string = fullfile(fileparts(fileparts(fileparts(mfilename("fullpath")))),"output")
end
names = ["RunId","Mode","Name","Status","GlobalSteps","Budget","LastCheckpoint","StartedAt","Folder"];
runs = table('Size',[0 numel(names)],'VariableTypes',["string","string","string","string","double","double","string","string","string"],'VariableNames',names);
d = dir(fullfile(root,"td3-*"));
d = d([d.isdir] & ~strcmp({d.name},"td3-cache"));
for k = 1:numel(d)
    folder = string(fullfile(d(k).folder,d(k).name));
    s = td3_run_state(folder);
    if any(s.status==["missing","unreadable"])
        % train_agent("td3",...) also writes output/td3-<mode>-*, without telemetry.
        kind = s.status;
        if isfile(fullfile(folder,"metadata.json")), kind = "train_agent"; end
        runs(end+1,:) = {d(k).name,"","",kind,NaN,NaN,"","",folder}; %#ok<AGROW>
        continue
    end
    ck = "";
    if isstruct(s.lastCheckpoint), ck = string(s.lastCheckpoint.id); end
    runs(end+1,:) = {s.runId,s.mode,s.name,s.status,s.globalSteps,s.budget,ck,s.startedAt,folder}; %#ok<AGROW>
end
[~,order] = sort(extractAfter(runs.RunId,strlength(runs.RunId)-19),"descend");   % yyyyMMdd-HHmmss-SSS
runs = runs(order,:);
end
