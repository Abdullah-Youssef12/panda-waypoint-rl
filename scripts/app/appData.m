function data = appData(action,root,varargin)
% Everything the app reads from disk or starts in the background goes through here.
% Runs are the folders made by train_agent. IK is listed as a run so it can be shown the same way.
arguments
    action (1,1) string
    root (1,1) string
end
arguments (Repeating)
    varargin
end
output = fullfile(root,"output");
switch action
    case "snapshot"
        jobs = appJobs(output);
        data.runs = listRuns(output,jobs);
        busy = jobs([jobs.alive]);
        data.locks = arrayfun(@(j)upper(string(j.draft.method))+" "+string(j.draft.name),busy(:));
    case "presets"
        data = presets;
    case "preset"
        list = presets;
        data = list(string({list.id})==string(varargin{1})).draft;
    case "detail"
        data = runDetail(output,string(varargin{1}));
    case "validate"
        data = validateDraft(varargin{1});
    case "preflight"
        data = preflight(output,varargin{1});
    case "start"
        draft = varargin{1};
        problems = validateDraft(draft);
        assert(isempty(problems),"app:draft","%s",strjoin(problems," "))
        job = newFolder(fullfile(output,"app-jobs"),"job");
        writelines(jsonencode(draft,PrettyPrint=true),fullfile(job,"draft.json"))
        pid = appStartMatlab(fullfile(job,"worker.log"),"appTrainWorker",job);
        writelines(string(pid),fullfile(job,"pid.txt"))
        data = "Training started in the background: "+upper(string(draft.method))+" "+string(draft.name)+ ...
            ". It appears in the run list after about a minute. Press Reload saved runs to update.";
    case "stop"
        job = appJobs(output,string(varargin{1}));
        assert(~isempty(job) && any([job.alive]),"app:stop","This run is not working in the background.")
        job = job(find([job.alive],1));
        writelines("stop",fullfile(job.folder,"stop.txt"))
        data = "Stop requested. The run ends within a few seconds; policies already saved can still be tested.";
    case "evaluate"
        folder = newFolder(output,"app-test");
        writelines(jsonencode(struct("runId",varargin{1},"checkpoint",varargin{2})),fullfile(folder,"request.json"))
        pid = appStartMatlab(fullfile(folder,"worker.log"),"appEvaluateWorker",folder,varargin{1},varargin{2});
        writelines(string(pid),fullfile(folder,"pid.txt"))
        data = "Test started in the background. It takes about a minute; press Reload saved runs to see the result.";
    case "playground"
        [controller,cfg] = appController(root,string(varargin{1}),string(varargin{2}));
        data = appPlayground(controller,varargin{3},cfg);
    otherwise
        error("app:action","Unknown action %s",action)
end
end

%% Runs
function runs = listRuns(output,jobs)
runs = struct("id",{},"folder",{},"kind",{},"label",{},"method",{});
frozen = frozenRuns(output);
items = [dir(fullfile(output,"sac-*"));dir(fullfile(output,"td3-*"))];
items = items([items.isdir]);
stamps = strings(1,0);
for k = 1:numel(items)
    id = string(items(k).name);
    token = regexp(id,"^(sac|td3)-(smoke|pilot|main|assessed)-(\d+)-(\d{8}-\d{6})-\d{3}$","tokens","once");
    if isempty(token), continue; end
    kind = token(2); name = "saved run";
    if token(3)=="451", kind = "pilot"; end   % the long pilots used the trainer's main mode
    names = dictionary(["smoke","pilot","main","assessed"],["short check","pilot","main run","main run"]);
    name = names(kind);
    if ismember(id,frozen.runs), kind = "final"; name = "final agent"; end
    mine = jobs(arrayfun(@(j)j.runId==id,jobs));
    if ~isempty(mine), name = string(mine(1).draft.name); end
    label = upper(token(1))+" · "+name+" · seed "+token(3)+" · "+when(token(4));
    runs(end+1) = struct("id",char(id),"folder",char(fullfile(output,id)),"kind",char(kind), ...
        "label",char(label),"method",char(token(1))); %#ok<AGROW>
    stamps(end+1) = token(4); %#ok<AGROW>
end
% Final agents first, then IK, then everything else from newest to oldest.
[~,order] = sort(stamps,"descend"); runs = runs(order);
final = strcmp({runs.kind},"final");
top = runs(final); [~,order] = sort(string({top.method}));
ik = struct("id",'ik',"folder",char(output),"kind",'final',"label",'IK · classical controller, no training',"method",'ik');
runs = [top(order),ik,runs(~final)];
end

function out = frozenRuns(output)
out = struct("runs",strings(1,0),"checkpoints",strings(1,0));
file = fullfile(output,"freeze.json");
if ~isfile(file), return; end
freeze = jsondecode(fileread(file));
for path = [string(freeze.sacFile),string(freeze.td3File)]
    [folder,name] = fileparts(path);
    [~,id] = fileparts(fileparts(folder));
    out.runs(end+1) = id; out.checkpoints(end+1) = name;
end
end

function text = when(stamp)
text = string(datetime(stamp,InputFormat="yyyyMMdd-HHmmss",Format="d MMM HH:mm",Locale="en_GB"));
end

%% One run
function d = runDetail(output,id)
d = struct("state","no run","reason","Choose a run at the top.","summary",{cell(0,2)}, ...
    "config",struct,"spec",struct,"episodes",table,"checkpoints",strings(0,1),"checkpointLabels",strings(0,1), ...
    "bestCheckpoint","","replays",struct("label",{},"folder",{},"controller",{},"caseId",{}), ...
    "evaluations",table,"evaluationFolders",strings(0,1));
if id=="", return; end
if id=="ik"
    d.state = "ready";
    d.reason = "IK needs no training. It can be tested, replayed and driven in Waypoints.";
    d.summary = {'Controller','Position-only inverse kinematics';'Training','None'; ...
        'Limits','Same 0.01 rad clip and safety checks as SAC and TD3'};
else
    folder = fullfile(output,id);
    assert(isfolder(folder),"app:run","This run folder no longer exists.")
    d = trainingDetail(d,output,folder,id);
end
[d.evaluations,d.evaluationFolders,d.replays] = findTests(output,id);
end

function d = trainingDetail(d,output,folder,id)
job = appJobs(output,id);
done = isfile(fullfile(folder,"run.mat"));
if done
    d.state = "completed"; d.reason = "Training finished.";
elseif ~isempty(job) && any([job.alive])
    d.state = "running"; d.reason = "Training in the background.";
    if any([job.stopAsked]), d.state = "stopping"; end
elseif ~isempty(job) && any([job.stopAsked])
    d.state = "stopped"; d.reason = "Stopped by you. Saved policies can still be tested.";
else
    d.state = "interrupted"; d.reason = "This run ended before it finished.";
    if ~isempty(job) && job(1).error~="", d.state = "failed"; d.reason = job(1).error; end
end
[cfg,method] = appRunConfig(folder);
known = done || ~isempty(job);
if known
    d.config.method = method; d.config.mode = extractBetween(id,"-","-"); d.config.mode = d.config.mode(1);
    for card = appSettings.'
        if card.path=="", continue; end
        value = readPath(cfg,card.path);
        if isempty(value), continue; end
        if card.only~="" && card.only~=method, value = "not used by "+upper(method); end
        d.config.(card.id) = value;
    end
    d.spec = draftFrom(cfg,method,d.config.mode,"copy");
    if ~isempty(job), d.config.name = string(job(1).draft.name); end
end

%% Episodes, under the column names the graphs use
file = fullfile(folder,"episodes.csv");
if isfile(file)
    raw = fileread(file);
    rows = sum(raw==newline)-1;   % the last line can be half written while training
    if rows>0
        e = readtable(file,TextType="string",VariableNamingRule="preserve");
        e = e(1:min(rows,height(e)),:);
        d.episodes = table(e.Episode,e.Stage,e.FirstWaypoint,e.GlobalStep,e.Steps,e.Return,e.Holds, ...
            e.Termination,e.Termination=="budget_cutoff",e.FinalErrorM,e.SquaredActionChange,e.Seconds, ...
            VariableNames=["Episode","Stage","StartWaypoint","GlobalStep","Steps","Return","Waypoints", ...
            "Outcome","Truncated","FinalErrorM","SquaredActionChange","WallSeconds"]);
    end
end

%% Saved policies
files = string({dir(fullfile(folder,"policies","policy-*.mat")).name}).';
d.checkpoints = sort(erase(files,".mat"));
frozen = frozenRuns(output);
steps = double(extractAfter(d.checkpoints,"policy-"));
d.checkpointLabels = compose("%d steps",steps);
if ~isempty(d.checkpoints), d.bestCheckpoint = d.checkpoints(end); end
match = find(frozen.runs==id,1);
if ~isempty(match)
    chosen = d.checkpoints==frozen.checkpoints(match);
    d.checkpointLabels(chosen) = d.checkpointLabels(chosen)+" (final)";
    d.bestCheckpoint = frozen.checkpoints(match);
end

%% Status table
total = NaN;
if known
    total = 4000;
    if d.config.mode=="pilot", total = 30000; end
    if ismember(d.config.mode,["main","assessed"]), total = cfg.budget; end
end
d.summary = {'Status',char(d.state);'Algorithm',char(upper(method))};
if ~isempty(d.episodes)
    last = d.episodes(end,:);
    d.summary = [d.summary; {'Steps done',sprintf('%d of %d',last.GlobalStep,total); ...
        'Stage now',sprintf('%d',last.Stage);'Episodes',sprintf('%d',height(d.episodes))}];
    speed = sum(d.episodes.Steps(max(1,end-19):end))/sum(d.episodes.WallSeconds(max(1,end-19):end));
    if ~done && isfinite(speed) && speed>0 && isfinite(total)
        d.summary(end+1,:) = {'Rough time left',sprintf('%.0f min',(total-last.GlobalStep)/speed/60)};
    end
elseif ~done
    d.summary(end+1,:) = {'Now','Preparing the practice routes. This can take about 30 minutes for a main run.'};
end
d.summary(end+1,:) = {'Saved policies',sprintf('%d',numel(d.checkpoints))};
if done
    m = load(fullfile(folder,"run.mat"),"metadata").metadata;
    d.summary(end+1,:) = {'Training time',sprintf('%.1f min',m.trainingSeconds/60)};
end
end

function value = readPath(cfg,path)
value = cfg;
for part = split(path,".").'
    if ~isfield(value,part), value = []; return; end
    value = value.(part);
end
end

%% Saved tests: the final test, rehearsals and tests started from the app
function [rows,keys,replays] = findTests(output,id)
rows = table; keys = strings(0,1);
replays = struct("label",{},"folder",{},"controller",{},"caseId",{});
folders = [dir(fullfile(output,"final-*"));dir(fullfile(output,"app-test-*")); ...
    dir(fullfile(output,"tuning-*"));dir(fullfile(output,"ik-*"))];
[~,order] = sort(string({folders.name}),"descend"); folders = folders(order);
rank = [find(startsWith(string({folders.name}),"final-")),find(~startsWith(string({folders.name}),"final-"))];
for k = rank
    folder = string(fullfile(folders(k).folder,folders(k).name));
    test = appTestInfo(folder);
    name = "IK"; checkpoint = "";
    if id~="ik"
        match = find([test.controllers.runId]==id,1);
        if isempty(match), continue; end
        name = test.controllers(match).name; checkpoint = test.controllers(match).checkpoint;
    elseif ~any([test.controllers.name]=="IK")
        continue
    end
    row = {test.label,test.status,extractAfter(checkpoint+" ","-"),"","","","",""};
    row{3} = strip(string(row{3})); if ismissing(row{3}), row{3} = ""; end
    if test.status=="completed"
        e = readtable(fullfile(folder,"episodes.csv"),TextType="string");
        e = e(e.Controller==name,:);
        row(4:8) = {sum(e.Success)+" / "+height(e),sum(e.Waypoints)+" / "+4*height(e), ...
            string(sum(e.JointLimit+e.Collision)),compose("%.1f",1000*median(e.FinalErrorM)), ...
            compose("%.2f",mean(e.SimulatedSeconds))};
        for j = 1:height(e)
            replays(end+1) = struct("label",test.label+" | "+name+" | route "+e.CaseId(j)+" | "+ ...
                replace(e.Termination(j),"_"," "),"folder",folder,"controller",name,"caseId",e.CaseId(j)); %#ok<AGROW>
        end
    end
    rows = [rows;cell2table(cellfun(@string,row,UniformOutput=false),VariableNames=["Test","Status", ...
        "Checkpoint","Success","Waypoints held","Unsafe","Median final error (mm)","Mean time (s)"])]; %#ok<AGROW>
    keys(end+1,1) = folder+"|"+name; %#ok<AGROW>
end
end

%% New runs
function list = presets
cfg = projectConfig;
list = struct("id",{},"name",{},"text",{},"draft",{});
add("smoke","Short check","4,000 steps through all three stages, a few minutes. It only checks that everything works; the agent will not be good.",cfg,"smoke")
add("final","Final settings, seed 401","The settings both final agents were trained with: 300,000 steps, about 3 hours or more.",cfg,"main")
for seed = [402 403]
    c = cfg; c.agentSeed = seed;
    add("seed"+seed,"Repeat with seed "+seed,"Same settings with a new agent seed, to see how much the result depends on luck. About 30 minutes of route building, then 3 hours or more.",c,"main")
end
add("pilot","Pilot","30,000 Stage 1 steps, about 15 minutes: a quick look at whether a setting can learn the last waypoint.",cfg,"pilot")

    function add(id,name,text,settings,mode)
        for method = ["sac","td3"]
            list(end+1) = struct("id",id+"-"+method,"name",upper(method)+": "+name,"text",text, ...
                "draft",draftFrom(settings,method,mode,id+"-"+method));
        end
    end
end

function draft = draftFrom(cfg,method,mode,name)
if mode=="assessed", mode = "main"; end
draft = struct("method",char(method),"name",char(name),"mode",char(mode));
defaults = projectConfig;
for card = appSettings.'
    if card.path=="" || ~card.editable, continue; end
    value = readPath(cfg,card.path);
    if isempty(value), value = readPath(defaults,card.path); end
    draft.(card.id) = value;
end
end

function problems = validateDraft(draft)
problems = strings(0,1);
if ~ismember(string(draft.method),["sac","td3"]), problems(end+1) = "Algorithm must be sac or td3."; end
if ~ismember(string(draft.mode),["smoke","pilot","main"]), problems(end+1) = "Run type must be smoke, pilot or main."; end
if isempty(regexp(string(draft.name),"^[\w][\w \-]{0,47}$","once"))
    problems(end+1) = "Run name needs 1 to 48 letters, digits, spaces or hyphens.";
end
for card = appSettings.'
    if isempty(card.range) || ~card.editable, continue; end
    v = draft.(card.id); r = card.range;
    if ~isscalar(v) || ~isfinite(v) || v<r(1) || v>r(2) || (r(3) && v~=fix(v))
        kind = "a number"; if r(3), kind = "a whole number"; end
        problems(end+1) = card.label+" must be "+kind+" from "+r(1)+" to "+r(2)+"."; %#ok<AGROW>
    end
end
if ~isempty(problems), return; end
cfg = projectConfig;
if ismember(draft.agentSeed,[cfg.trainSeeds cfg.validationSeed cfg.tuningSeed cfg.evaluationSeed])
    problems(end+1) = "Agent seed must differ from the route seeds (31, 32, 33, 101, 201, 301).";
end
if draft.miniBatch>draft.buffer, problems(end+1) = "Batch size cannot exceed the replay buffer."; end
if draft.noiseMin>draft.noise, problems(end+1) = "TD3 lowest noise cannot exceed the starting noise."; end
if mod(draft.budget*0.1,1)~=0, problems(end+1) = "Step budget must be a multiple of 10."; end
end

function checks = preflight(output,draft)
free = java.io.File(char(output)).getUsableSpace/2^30;
jobs = appJobs(output); busy = sum([jobs.alive]);
rows = {"Settings","pass","All values are in range"; ...
    "Disk space",passFail(free>5),compose("%.0f GB free (5 GB needed)",free); ...
    "Toolbox",passFail(license("test","Reinforcement_Learn_Toolbox")==1 || ~isempty(ver("rl"))),"Reinforcement Learning Toolbox"; ...
    "Other training",passFail(busy<2),busy+" run(s) working now (2 at most)"};
if ~isempty(validateDraft(draft)), rows{1,2} = "fail"; rows{1,3} = strjoin(validateDraft(draft)," "); end
checks = cell2table(cellfun(@string,rows,UniformOutput=false),VariableNames=["Check","Status","Detail"]);
end

function text = passFail(ok)
text = "fail"; if ok, text = "pass"; end
end

function folder = newFolder(parent,kind)
folder = fullfile(parent,kind+"-"+string(datetime("now",Format="yyyyMMdd-HHmmss-SSS")));
assert(~isfolder(folder),"app:folder","Folder already exists.")
mkdir(folder)
end
