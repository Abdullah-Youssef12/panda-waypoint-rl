function test = appTestInfo(folder)
% What one saved test folder holds: which controllers, which checkpoints, which routes and its status.
[~,id] = fileparts(string(folder));
stamp = regexp(id,"\d{8}-\d{6}(?=-\d{3}$)","match","once");
date = string(datetime(stamp,InputFormat="yyyyMMdd-HHmmss",Format="d MMM HH:mm",Locale="en_GB"));
kinds = dictionary(["final","tuning","ik","app"], ...
    ["Final test (seed 301)","Rehearsal (seed 201)","IK rehearsal (seed 201)","App test (seed 201)"]);
kind = extractBefore(id,"-");
test = struct("label",kinds(kind)+" · "+date,"seed",201,"status","completed","sharedSource","", ...
    "controllers",struct("name",{},"runId",{},"checkpoint",{}));
if kind=="final", test.seed = 301; end
file = fullfile(folder,"metadata.json");
if isfile(file)
    meta = jsondecode(fileread(file));
    test.sharedSource = string(meta.sharedSource);
    if isfield(meta,"controllers") && ~isempty(meta.controllers)
        list = meta.controllers;
        if isstruct(list), list = num2cell(list); end
        for k = 1:numel(list)
            if ~isempty(list{k}), add(string(list{k}.method),string(list{k}.file)); end
        end
    end
    if ismember(kind,["final","tuning","ik"]), add("ik",""); end
    return
end
%% A test that is still running, or one that failed
test.status = "failed";
file = fullfile(folder,"request.json");
if isfile(file)
    request = jsondecode(fileread(file));
    add(extractBefore(string(request.runId)+"-","-"), ...
        "output/"+string(request.runId)+"/policies/"+string(request.checkpoint)+".mat")
    pid = fullfile(folder,"pid.txt");
    if ~isfile(fullfile(folder,"error.txt")) && isfile(pid) && appProcessAlive(str2double(fileread(pid)))
        test.status = "running";
    end
end

    function add(method,path)
        runId = "ik"; checkpoint = "";
        if method~="ik"
            [folderPart,checkpoint] = fileparts(replace(path,"\","/"));
            [~,runId] = fileparts(fileparts(folderPart));
        end
        test.controllers(end+1) = struct("name",upper(method),"runId",runId,"checkpoint",checkpoint);
    end
end
