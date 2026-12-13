function data = td3DataAdapter(action,root,varargin)
% All workstation backend calls and run-file reads live here (td3-contract/1).
arguments
    action (1,1) string
    root (1,1) string
end
arguments (Repeating)
    varargin
end
switch action
    case "snapshot"
        data = struct('runs',struct('id',{},'folder',{},'mode',{},'label',{}),'locks',strings(0,1), ...
            'reason',"No run yet. Backend contract is unavailable.",'capabilities', ...
            struct('start',false,'stop',false,'resume',false,'evaluate',false,'replay',false,'export',false));
        if ~contractReady(root), return; end
        prepareBackend(root);
        data.runs = listRuns(root);
        data.locks = lockWarnings(root);
        data.capabilities.start = hasFunction(root,'td3_launch') && hasFunction(root,'td3_preflight') && hasFunction(root,'td3RunSpec');
        data.capabilities.stop = hasFunction(root,'td3_request_stop');
        data.capabilities.resume = hasFunction(root,'td3_run_spec');
        data.capabilities.replay = hasFunction(root,'td3_replay');
        data.capabilities.evaluate = hasFunction(root,'td3_evaluate_launch') && hasFunction(root,'td3_list_evals');
        data.capabilities.export = true; % GUI-local read-only exporter; no backend API or worker.
        data.reason = "Saved telemetry; use Reload saved runs to update. Evaluate starts a background worker; Export captures saved evidence locally.";
        if ~isempty(data.locks), data.reason = data.reason+" [!] "+strjoin(data.locks," | "); end
    case "preset"
        name = string(varargin{1});
        if name == "baseline-defaults"
            data = struct('name','baseline-defaults','mode','smoke','budget',600, ...
                'checkpointEvery',200,'traceEvery',1,'monitor',false,'overrides',struct(), ...
                'rewardOverrides',struct(),'approvalNote','','resumeFrom','');
        else
            % Saved full specifications are evidence; never manufacture an approval note.
            runs = listRuns(root); data = [];
            for k = 1:numel(runs)
                run = readJson(fullfile(runs(k).folder,'run.json'),'td3-run/1');
                if isfield(run,'name') && string(run.name)==name && isfield(run,'spec')
                    data = draftFromSpec(run.spec); break;
                end
            end
            staged = fullfile(root,'scripts','td3','presets',name+".json"); % prepared by a td3_runN_launch dry run
            if isempty(data) && isfile(staged)
                data = draftFromSpec(jsondecode(fileread(staged)));
            end
            assert(~isempty(data),'td3:PresetUnavailable', ...
                'Preset %s has no recorded run spec yet. See TUNING.md / SPEED.md; no values were guessed.',name);
            data.resumeFrom = ''; % A preset always proposes a fresh run.
        end
    case "detail"
        data = struct('state',"No run yet",'summary',{{'Status','No run yet'}}, ...
            'config',struct(),'configSource',"No inspected options yet",'spec',struct(), ...
            'variantText',"off (legacy/default)", ...
            'episodes',table(),'learning',table(),'events',table(),'checkpoints',strings(0,1), ...
            'replays',struct('label',{},'source',{},'which',{}),'evaluations',table(),'evaluationFolders',strings(0,1), ...
            'reason',"No run yet. Select a saved run or prepare a draft.");
        inspected = readJson(fullfile(root,'docs','td3','evidence','gate0','td3-options.json'),"");
        if isfield(inspected,'options')
            data.config = optionConfig(inspected.options);
            data.config.inspection = inspected;
            data.configSource = "R2026a default as built by makeTD3, inspected 11 Dec";
        end
        if ~contractReady(root) || isempty(varargin) || strlength(string(varargin{1}))==0, return; end
        prepareBackend(root);
        folder = runFolder(root,string(varargin{1}));
        run = readJson(fullfile(folder,'run.json'),'td3-run/1');
        data.config = struct(); data.configSource = "Selected run.json.agentOptions";
        if ~isempty(fieldnames(run))
            data.config = normalizedConfig(run);
            if isfield(run,'variant') && isfield(run.variant,'summary')
                data.variantText = string(run.variant.summary);
            elseif isfield(run,'spec') && isfield(run.spec,'variant')
                [~,data.variantText] = td3Variant(run.spec.variant);
            end
            if isfield(run,'spec'), data.spec = draftFromSpec(run.spec); end
            if hasFunction(root,'td3_run_spec') && isfile(fullfile(folder,'spec.mat'))
                try
                    data.spec = draftFromSpec(td3_run_spec(folder));
                catch err
                    data.spec = struct(); data.reason = "Saved spec unavailable: "+string(err.message);
                end
            end
        else
            data.variantText = "Awaiting run.json";
            data.reason = "run.json not written yet or unavailable. Waiting for the worker; no defaults substituted.";
        end
        if hasFunction(root,'td3_run_state')
            try
                state = td3_run_state(folder);
            catch err
                state = struct('status',"unreadable",'message',string(err.message));
            end
        else
            state = readJson(fullfile(folder,'state.json'),'td3-state/1');
        end
        if isfield(state,'status')
            data.state = string(state.status); data.summary = stateSummary(state);
            if isfield(state,'message'), data.reason = string(state.message); end
            if isfield(state,'error') && strlength(string(state.error))>0
                data.reason = data.reason+" Error: "+string(state.error);
            end
        end
        if isfield(run,'rewardDiffersFromShared') && run.rewardDiffersFromShared
            data.reason = "[!] TD3-only reward variant: returns are not on SAC's reward scale. "+data.reason;
        end
        if isfield(run,'resume') && isfield(run.resume,'kind') && string(run.resume.kind)~="fresh"
            data.reason = data.reason+" [!] Checkpoint continuation: exact equivalence is not claimed. See run.resume.missing in Configure.";
        end
        data.episodes = readCsv(fullfile(folder,'episodes.csv'));
        required = {'Episode','GlobalStep','Return','Outcome','Truncated'};
        if ~all(ismember(required,data.episodes.Properties.VariableNames))
            data.episodes = table();
        elseif ~isempty(data.episodes)
            valid = isfinite(data.episodes.Episode) & isfinite(data.episodes.GlobalStep) & isfinite(data.episodes.Return);
            data.episodes = data.episodes(valid,:);
            if ismember('StartWaypoint',data.episodes.Properties.VariableNames)
                data.episodes = movevars(data.episodes,'StartWaypoint','After','Episode');
            end
        end
        data.learning = readCsv(fullfile(folder,'learning.csv')); % NaN stays NaN: no update is not a zero loss.
        data.events = readCsv(fullfile(folder,'events.csv'));
        if hasFunction(root,'td3_checkpoints')
            try
                ck = td3_checkpoints(folder);
            catch err
                ck = table(); data.reason = data.reason+" [!] Checkpoints unavailable: "+string(err.message);
            end
            if ~isempty(ck) && ismember('Id',ck.Properties.VariableNames), data.checkpoints = string(ck.Id); end
            if ~isempty(ck) && ismember('id',ck.Properties.VariableNames), data.checkpoints = string(ck.id); end
        end
        data.replays = savedReplays(folder);
        [data.evaluations,data.evaluationFolders] = runEvaluations(root,folder);
    case "validate"
        data = td3ValidateDraft(varargin{1});
        if isempty(data) && hasFunction(root,'td3RunSpec')
            try
                prepareBackend(root); buildSpec(varargin{1});
            catch err
                data(end+1) = string(err.message);
            end
        end
    case "preflight"
        prepareBackend(root); data = td3_preflight(buildSpec(varargin{1}));
    case "spec"
        prepareBackend(root); data = buildSpec(varargin{1});
    case "continuation"
        prepareBackend(root); folder = runFolder(root,string(varargin{1}));
        id = string(varargin{2}); ck = td3DataAdapter("detail",root,string(varargin{1}));
        assert(ismember(id,ck.checkpoints),'td3:Checkpoint','Select a backend-verified checkpoint.');
        data = draftFromSpec(td3_run_spec(folder));
        data.resumeFrom = char(fullfile(folder,'checkpoints',id));
        name = char(data.name); data.name = [name(1:min(numel(name),39)) '-continue'];
    case "start"
        assert(contractReady(root),'td3:BackendUnavailable','Backend contract is unavailable.');
        problems = td3DataAdapter("validate",root,varargin{1});
        assert(isempty(problems),'td3:InvalidDraft','%s',strjoin(problems," "));
        prepareBackend(root); spec = buildSpec(varargin{1});
        checks = td3_preflight(spec);
        assert(istable(checks) && all(ismember({'Check','Status','Detail'},checks.Properties.VariableNames)), ...
            'td3:PreflightSchema','Expected Check, Status and Detail from td3_preflight.');
        failed = strcmpi(string(checks.Status),'fail');
        assert(~any(failed),'td3:PreflightFailed','%s',strjoin(string(checks.Detail(failed)),newline));
        folder = td3_launch(spec);
        data = "Launch requested: "+string(folder)+". Watch recorded state; this is not completion.";
    case "stop"
        prepareBackend(root); folder = runFolder(root,string(varargin{1}));
        current = td3_run_state(folder);
        assert(ismember(string(current.status),["starting","running","stopping"]), ...
            'td3:InvalidState','Only an active run can receive a stop request.');
        td3_request_stop(folder);
        data = "Stop requested. Wait for stopped state and a verified checkpoint; saving is not yet confirmed.";
    case "evaluate"
        % Nonblocking: a background MATLAB runs td3_evaluate on the 10 seed-201 tuning cases (never 301).
        prepareBackend(root); folder = runFolder(root,string(varargin{1}));
        evalDir = td3_evaluate_launch(string(folder),string(varargin{2}));
        data = "Evaluation started: "+string(evalDir)+". It is listed below when finished; this is not completion.";
    case "evalcases"
        data = evaluationCases(string(varargin{1}));
    case "benchmark"
        prepareBackend(root); data = benchmarkLines(root,string(varargin{1}));
    case "variant"
        prepareBackend(root); variant = struct();
        if isfield(varargin{1},'variant'), variant = varargin{1}.variant; end
        [~,data] = td3Variant(variant);
    case "playground"
        % Waypoints tab: the selected run's own greedy agent on hand-placed points; saved files only, no learning.
        prepareBackend(root); source = runFolder(root,string(varargin{1}));
        if string(varargin{2})~="", source = fullfile(source,'checkpoints',string(varargin{2})); end
        data = td3Playground(source,varargin{3});
    case "replay"
        prepareBackend(root); item = varargin{1};
        data = td3GuiReplay(root,string(item.source),item.which,varargin{2});
    otherwise
        error('td3:BackendUnavailable','%s awaits a nonblocking backend API.',action);
end
end

function yes = contractReady(root)
p = fullfile(root,'docs','td3','CONTRACT.md');
yes = isfile(p) && contains(fileread(p),'td3-contract/1');
end

function runs = listRuns(root)
runs = struct('id',{},'folder',{},'mode',{},'label',{});
if ~hasFunction(root,'td3_list_runs'), return; end
prepareBackend(root); rows = td3_list_runs(fullfile(root,'output'));
for k = 1:height(rows)
    % Legacy train_agent and eval/cache folders are not workstation training runs.
    if ~ismember(string(rows.Mode(k)),["smoke","dev"])
        run = readJson(fullfile(rows.Folder(k),'run.json'),'td3-run/1');
        if ~isfield(run,'mode') || ~ismember(string(run.mode),["smoke","dev"]), continue; end
    end
    runs(end+1) = struct('id',char(rows.RunId(k)),'folder',char(rows.Folder(k)),'mode',char(rows.Mode(k)),'label',''); %#ok<AGROW>
end
runs = td3RunLabels(runs);
end

function warnings = lockWarnings(root)
warnings = strings(0,1);
locks = dir(fullfile(root,'output','td3-*','run.lock'));
for k = 1:numel(locks)
    file = fullfile(locks(k).folder,locks(k).name);
    try
        pid = str2double(strtrim(fileread(file)));
        if hasFunction(root,'td3ProcessAlive') && isfinite(pid) && ~td3ProcessAlive(pid), continue; end
        [~,id] = fileparts(locks(k).folder);
        warnings(end+1) = "run.lock held or unverified: "+string(id)+", PID "+pid; %#ok<AGROW>
    catch
        warnings(end+1) = "Unreadable run.lock: "+string(locks(k).folder); %#ok<AGROW>
    end
end
end

function folder = runFolder(root,id)
runs = listRuns(root); k = find(strcmp({runs.id},id),1);
assert(~isempty(k),'td3:UnknownRun','Selected run is unavailable in output/td3-*.');
folder = string(runs(k).folder);
end

function data = readJson(file,schema)
data = struct();
if ~isfile(file), return; end
try
    value = jsondecode(fileread(file));
    if isstruct(value) && isscalar(value) && (strlength(schema)==0 || ...
            (isfield(value,'schema') && strcmp(value.schema,schema))), data = value; end
catch
    % Retry atomic replacements on the next poll.
end
end

function result = readCsv(file)
result = table();
if ~isfile(file), return; end
try
    raw = fileread(file); rows = sum(raw==newline)-1;
    if rows<1, return; end
    result = readtable(file,TextType="string",VariableNamingRule="preserve");
    result = result(1:min(rows,height(result)),:); % Ignore incomplete append.
catch
    % Missing/being-created telemetry stays empty.
end
end

function config = optionConfig(options)
config = struct('actualAgentOptions',options);
mapping = {'discountFactor','DiscountFactor';'batchSize','MiniBatchSize'; ...
    'bufferCapacity','ExperienceBufferLength';'targetUpdateFactor','TargetSmoothFactor'; ...
    'policyUpdateFrequency','PolicyUpdateFrequency';'learningFrequency','LearningFrequency'; ...
    'warmStartSteps','NumWarmStartSteps';'maxMiniBatchPerEpoch','MaxMiniBatchPerEpoch'; ...
    'targetUpdateFrequency','TargetUpdateFrequency'};
for k = 1:size(mapping,1)
    if isfield(options,mapping{k,2}), config.(mapping{k,1}) = options.(mapping{k,2}); end
end
if isfield(options,'ExplorationModel')
    config.explorationNoise = options.ExplorationModel;
    if isfield(options.ExplorationModel,'StandardDeviationMin'), config.explorationFloor = options.ExplorationModel.StandardDeviationMin; end
    if isfield(options.ExplorationModel,'StandardDeviationDecayRate')
        config.noiseDecay = options.ExplorationModel.StandardDeviationDecayRate;
    end
end
if isfield(options,'TargetPolicySmoothModel')
    noise = options.TargetPolicySmoothModel; config.smoothingNoise = noise;
    if isfield(noise,'StandardDeviationMin'), config.smoothingFloor = noise.StandardDeviationMin; end
    if isfield(noise,'UpperLimit'), config.smoothingLimit = noise.UpperLimit; end
end
for item = ["Actor","Critic"]
    key = item+"OptimizerOptions";
    if isfield(options,key)
        config.(lower(item)+"LearnRate") = [options.(key).LearnRate];
        config.optimizer.(lower(item)) = options.(key);
    end
end
end

function config = normalizedConfig(run)
config = struct();
if isfield(run,'spec'), config = draftFromSpec(run.spec); end
if isfield(run,'agentOptions')
    actual = optionConfig(run.agentOptions);
    for key = string(fieldnames(actual)).', config.(key) = actual.(key); end
end
for key = ["configuration","seeds","stageSteps","resume","rewardDiffersFromShared","sharedSource","sharedReward","source","caseDigest"]
    if isfield(run,key), config.(key) = run.(key); end
end
if isfield(run,'variant'), config.variantRecord = run.variant; end
if isfield(run,'configuration')
    cfg = run.configuration;
    if isfield(cfg,'hiddenUnits'), config.hiddenUnits = cfg.hiddenUnits; end
    if isfield(cfg,'stageShares'), config.curriculum = cfg.stageShares; end
    if isfield(cfg,'maxIncrement'), config.actionBound = cfg.maxIncrement; end
    if isfield(cfg,'reward')
        config.taskRules = cfg.reward;
        config.rewardProgress = cfg.reward.progressPerMetre; config.rewardWaypoint = cfg.reward.waypoint;
    end
end
if isfield(run,'seeds')
    config.seed = run.seeds.train; config.agentSeed = run.seeds.agent;
end
end

function draft = draftFromSpec(spec)
draft = spec;
if isfield(draft,'schema'), draft = rmfield(draft,'schema'); end
if string(draft.mode)=="dev", draft.mode = 'development'; end
if ~isfield(draft,'rewardOverrides'), draft.rewardOverrides = struct(); end
if ~isfield(draft,'variant'), draft.variant = struct(); end
end

function spec = buildSpec(draft)
allowed = {'name','mode','budget','checkpointEvery','traceEvery','monitor','overrides','rewardOverrides','variant','approvalNote','resumeFrom'};
assert(all(ismember(fieldnames(draft),allowed)),'td3:UnsupportedDraft','Unsupported draft fields; nothing will be silently dropped.');
mode = string(draft.mode); if mode=="development", mode = "dev"; end
pairs = namedargs2cell(rmfield(draft,'mode'));
spec = td3RunSpec(mode,pairs{:});
end

function items = savedReplays(folder)
items = struct('label',{},'source',{},'which',{});
rows = readCsv(fullfile(folder,'traces','index.csv'));
if all(ismember({'Episode','CaseId','File'},rows.Properties.VariableNames))
    for k = 1:height(rows)
        if isfile(fullfile(folder,rows.File(k)))
            items(end+1) = struct('label',char("Noisy training | episode "+rows.Episode(k)+" | "+rows.CaseId(k)), ...
                'source',char(folder),'which',rows.Episode(k)); %#ok<AGROW>
        end
    end
end
% Both the contracted nested layout and current evaluator's sibling layout.
folders = [dir(fullfile(folder,'evaluations','*')); dir(fullfile(fileparts(folder),'td3-eval-*'))];
[~,id] = fileparts(folder);
for k = 1:numel(folders)
    evalDir = string(fullfile(folders(k).folder,folders(k).name));
    info = readJson(fullfile(evalDir,'eval.json'),'td3-eval/1');
    if ~isfield(info,'runId') || string(info.runId)~=string(id), continue; end
    if ~isfield(info,'seed') || ~isscalar(info.seed) || info.seed==301, continue; end
    cases = readCsv(fullfile(evalDir,'episodes.csv'));
    if ~ismember('CaseId',cases.Properties.VariableNames), continue; end
    for j = 1:height(cases)
        if ismember('Controller',cases.Properties.VariableNames) && string(cases.Controller(j))~="TD3", continue; end
        if ~isfile(fullfile(evalDir,"TD3-"+cases.CaseId(j)+".csv")), continue; end
        items(end+1) = struct('label',char("Greedy frozen | "+string(folders(k).name)+" | "+cases.CaseId(j)), ...
            'source',char(evalDir),'which',char(cases.CaseId(j))); %#ok<AGROW>
    end
end
end

function summary = stateSummary(state)
summary = {'Status',char(string(state.status))};
mapping = {'stage','Curriculum stage','';'globalSteps','Global environment steps','steps'; ...
    'budget','Step budget','steps';'stageStepsDone','Stage steps used','steps'; ...
    'episodes','Episodes','count';'learnCalls','MATLAB learn calls','count'; ...
    'criticGradientSteps','Critic optimizer updates','count';'actorGradientSteps','Actor optimizer updates','count'; ...
    'wallSeconds','Run wall time','s';'trainingSeconds','Time inside train()','s'; ...
    'stepsPerSecond','Recent throughput (20 episodes)','steps/training s'; ...
    'ageSeconds','State age','s';'checkpointAgeSeconds','Checkpoint age','s'; ...
    'updatedAt','State last written','local timestamp'};
for k = 1:size(mapping,1)
    if isfield(state,mapping{k,1})
        value = state.(mapping{k,1});
        if isempty(value) || (isnumeric(value) && any(~isfinite(value),'all')), value = "Unavailable"; else, value = numText(value); end
        summary(end+1,:) = {mapping{k,2},char(value+" "+mapping{k,3})}; %#ok<AGROW>
    end
end
if isfield(state,'recent') && isstruct(state.recent)
    names = {'window','Window episodes (count)';'meanReturn','Mean return (reward sum)'; ...
        'successRate','Success rate (fraction)';'meanWaypoints','Mean waypoints (0-4)'; ...
        'timeouts','Timeouts (count)';'jointLimits','Joint limits (count)'; ...
        'collisions','Self collisions (count)';'truncated','Administrative truncations (count)'};
    for k = 1:size(names,1)
        if ~isfield(state.recent,names{k,1}), continue; end
        value = state.recent.(names{k,1});
        if isempty(value), text = "Unavailable (no window yet)"; else, text = numText(value); end
        summary(end+1,:) = {['Recent ' names{k,2}],char(text)}; %#ok<AGROW>
    end
end
for key = ["lastCheckpoint","stale","interrupted","stopFile","hasPolicy"]
    if isfield(state,key)
        summary(end+1,:) = {char(key),char(string(jsonencode(state.(key))))}; %#ok<AGROW>
    end
end
end

function yes = hasFunction(root,name)
yes = isfile(fullfile(root,'src','td3',name+".m")) || isfile(fullfile(root,'scripts','td3',name+".m"));
end

function prepareBackend(root)
addpath(fullfile(root,'config')); addpath(genpath(fullfile(root,'src')));
addpath(fullfile(root,'scripts','td3')); addpath(fullfile(root,'scripts','visualization'));
end

function [rows,folders] = runEvaluations(root,folder)
% This run's evaluations from td3_list_evals (sibling output/td3-eval-*), newest first; empty if none.
rows = table(); folders = strings(0,1);
if ~hasFunction(root,'td3_list_evals'), return; end
[~,id] = fileparts(folder);
try
    evals = td3_list_evals(fullfile(root,'output'));
catch
    return
end
evals = evals(evals.RunId==string(id),:);
if ~isempty(evals)
    rows = evals(:,{'EvalId','Status','Checkpoint','Successes','Cases','Waypoints','MedianFinalErrorM','Message'});
    rows = convertvars(rows,@isnumeric,@(x) arrayfun(@numText,x));
    rows.Properties.VariableNames = {'Evaluation','Status','Checkpoint','Successes','Cases','Waypoints','Median final error (m)','Message'};
    folders = string(evals.Folder);
    rows.Variant = repmat("off (legacy/default)",height(rows),1);
    rows.TD3Code = repmat("Not recorded",height(rows),1);
    for k = 1:height(rows)
        info = readJson(fullfile(folders(k),'eval.json'),'td3-eval/1');
        if isfield(info,'variant'), rows.Variant(k) = string(info.variant);
        elseif string(evals.Status(k))~="completed", rows.Variant(k) = "Awaiting eval.json"; end
        rows.TD3Code(k) = evaluationCode(info);
    end
end
end

function rows = evaluationCases(evalDir)
% Per-case results of one saved development evaluation, display-formatted.
rows = readCsv(fullfile(evalDir,'episodes.csv'));
if isempty(rows) || ~ismember('CaseId',rows.Properties.VariableNames), rows = table(); return; end
if ismember('Controller',rows.Properties.VariableNames), rows = rows(rows.Controller=="TD3",:); end
keep = intersect({'CaseId','Success','Waypoints','Termination','FinalErrorM','MeanIncrementRad','SimulatedSeconds','Return'}, ...
    rows.Properties.VariableNames,'stable');
rows = convertvars(rows(:,keep),@isnumeric,@(x) arrayfun(@numText,x));
headings = dictionary(["CaseId" "Success" "Waypoints" "Termination" "FinalErrorM" "MeanIncrementRad" "SimulatedSeconds" "Return"], ...
    ["Case" "Success (1/0)" "Waypoints reached" "Termination" "Final error (m)" "Mean increment (rad)" "Simulated time (s)" "Return"]);
rows.Properties.VariableNames = cellstr(headings(string(keep)));
end

function lines = benchmarkLines(root,id)
% Compare saved evaluations at their actual checkpoints, never training/smoke returns.
baseline = fullfile(root,'output','td3-eval-20261212-144122-614');
lines = ["Benchmark: selected run vs run 3 ckpt-0160083; same frozen 10 seed-201 full-route cases (starts at W1)."; ...
    "Use the actual evaluated checkpoint, including for a stopped run. Training and wiring smoke returns are secondary; bundled changes need ablations."];
base = readJson(fullfile(baseline,'eval.json'),'td3-eval/1');
if ~isfield(base,'checkpoint') || string(base.checkpoint)~="ckpt-0160083" || ...
        ~isfield(base,'runId') || string(base.runId)~="td3-dev-20261212-100303-651"
    lines(end+1) = "Baseline evidence unavailable; no matched result claimed."; return;
end
lines(end+1) = "Run 3 baseline: "+evalScore(base);
if id=="", lines(end+1) = "Select a run; no evaluation selected."; return; end
run = readJson(fullfile(root,'output',id,'run.json'),'td3-run/1');
if isfield(run,'mode') && string(run.mode)=="smoke"
    lines(end+1) = "Selected: "+id+" | wiring smoke only, not a development result."; return;
end
evals = td3_list_evals(fullfile(root,'output'));
evals = evals(evals.RunId==id & evals.Status=="completed",:);
lines(end+1) = "Selected: "+id;
if isempty(evals), lines(end+1) = "No completed frozen evaluation yet; comparison pending."; return; end
for k = 1:height(evals)
    folder = string(evals.Folder(k)); info = readJson(fullfile(folder,'eval.json'),'td3-eval/1');
    if ~isfield(info,'checkpoint')
        lines(end+1) = "Evaluation metadata unavailable; retry after refresh."; continue; %#ok<AGROW>
    end
    match = false;
    try
        a = load(fullfile(baseline,'cases.mat'),'cases','cfg');
        b = load(fullfile(folder,'cases.mat'),'cases','cfg');
        ca = readCsv(fullfile(baseline,'episodes.csv')); cb = readCsv(fullfile(folder,'episodes.csv'));
        ca = ca(ca.Controller=="TD3",:); cb = cb(cb.Controller=="TD3",:);
        match = info.seed==201 && info.cases==10 && height(ca)==10 && height(cb)==10 && ...
            contains(string(info.policy),'greedy') && isequal(sort(ca.CaseId),sort(cb.CaseId)) && ...
            isequaln(a.cases,b.cases) && isequaln(a.cfg,b.cfg) && strcmp(base.sharedSource,info.sharedSource);
    catch
        % Missing geometry/provenance is unverified, not a match inferred from the seed.
    end
    label = "[!] Frozen-case/config match unverified";
    if match, label = "[i] Same frozen 10 cases, config and shared source verified"; end
    source = string(info.checkpoint); if source=="", source = "policy.mat (recorded evaluation source)"; end
    lines(end+1) = label+" | "+source+" | "+evalScore(info); %#ok<AGROW>
    lines(end+1) = evaluationCode(info); %#ok<AGROW>
end
end

function text = evaluationCode(info)
text = "TD3 code identity not recorded";
if isfield(info,'identity') && isfield(info.identity,'td3CodeChanged')
    text = "[i] TD3 code matches training digest";
    if info.identity.td3CodeChanged, text = "[!] TD3 code changed since training; see eval.json.identity"; end
end
end

function text = evalScore(info)
text = "Metrics unavailable";
keys = {'successes','cases','waypoints','jointLimits','collisions','medianFinalErrorM'};
if ~all(isfield(info,keys)), return; end
text = compose('%d/%d successes; %d waypoints; %d joint limits; %d self collisions; median final error %.4g m', ...
    info.successes,info.cases,info.waypoints,info.jointLimits,info.collisions,info.medianFinalErrorM);
end

function text = numText(value)
% Readable numbers: integers as is, others to 4 significant digits (whole units at 1000 or more).
if ~isnumeric(value) || isempty(value), text = string(jsonencode(value)); return; end
parts = strings(1,numel(value));
for k = 1:numel(value)
    v = double(value(k));
    if ~isfinite(v) || v==round(v)
        parts(k) = string(v);
    elseif abs(v)>=1000
        parts(k) = sprintf('%.0f',v);
    else
        parts(k) = sprintf('%.4g',v);
    end
end
text = strjoin(parts,", "); if numel(value)>1, text = "["+text+"]"; end
end
