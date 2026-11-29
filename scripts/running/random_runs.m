function [folder,added] = random_runs(n,seed,options)
% Run seeded scenario demonstrations and save every real task transition.
arguments
    n (1,1) double {mustBeInteger,mustBePositive}
    seed (1,1) double {mustBeInteger,mustBeNonnegative,mustBeLessThanOrEqual(seed,4294967295)}
    options.Show (1,1) logical = true
    options.Folder (1,1) string = ""
    options.Configuration (1,1) struct = projectConfig
end

%% 1. Start a batch, or append to this GUI session's own output folder
cfg = options.Configuration;
folder = options.Folder;
records = struct("runId",{},"seed",{},"scenario",{},"caseData",{},"plan",{},"termination",{});
runs = table;
if folder==""
    folder = makeRunFolder("random-runs");
else
    root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
    folder = string(java.io.File(folder).getCanonicalPath());
    parent = string(java.io.File(fullfile(root,"output")).getCanonicalPath());
    [location,name] = fileparts(folder);
    assert(strcmpi(location,parent) && startsWith(name,"random-runs-"), ...
        "Append only to a random-runs folder; validation evidence is read-only")
    saved = load(fullfile(folder,"random-runs.mat"),"cfg","seed","runs","records");
    assert(isequaln(cfg,saved.cfg) && seed==saved.seed,"Session settings or seed changed")
    runs = saved.runs;
    records = saved.records;
end
first = height(runs)+1;
last = height(runs)+n;
assert(seed+5*ceil(last/5)-1<=2^32-1,"Batch would exceed the seed range")

%% 2. Shuffle a balanced deck; a run's own seed reproduces its reset and drive
% Every five runs contain each intention once. Actual outcomes are never assigned.
names = ["success","timeout","joint_limit","self_collision","random"];
stream = RandStream("mt19937ar",Seed=seed);
order = zeros(1,5*ceil(last/5));
for cycle = 1:ceil(last/5)
    order((cycle-1)*5+(1:5)) = randperm(stream,5);
end
model = pandaModel(cfg);
for k = first:last
    scenarioIndex = order(k);
    runSeed = seed+5*floor((k-1)/5)+scenarioIndex-1;
    drive = RandStream("mt19937ar",Seed=runSeed);
    caseData = sampleCases(model,cfg,runSeed,1,3);
    scenario = names(scenarioIndex);
    switch scenario
        case "success"
            noise = 0.02+0.03*rand(drive);
            [controller,caseData,plan] = scenarioController(scenario,model,cfg,caseData, ...
                Stream=drive,Noise=noise);
        case "timeout"
            hold = randi(drive,cfg.holdSteps-1);
            [controller,caseData,plan] = scenarioController(scenario,model,cfg,caseData,Hold=hold);
        case "joint_limit"
            joint = randi(drive,7);
            direction = 2*randi(drive,2)-3;
            [controller,caseData,plan] = scenarioController(scenario,model,cfg,caseData, ...
                Joint=joint,Direction=direction);
        case "self_collision"
            [~,boundary,deep] = collisionFixture(model,cfg,caseData.q0,drive);
            % Aim half a step past the boundary: a crash that only grazes it can read
            % as safe again once the trace is rounded into the CSV.
            step = (deep-caseData.q0)/max(abs(deep-caseData.q0)./cfg.maxIncrement);
            goal = boundary+0.5*step;
            if pandaSafety(model,goal)~="self_collision"
                goal = boundary;
            end
            [controller,caseData,plan] = scenarioController(scenario,model,cfg,caseData,Goal=goal);
        case "random"
            [controller,caseData,plan] = scenarioController(scenario,model,cfg,caseData,Stream=drive);
    end
    [result,trace] = rolloutCase(controller,model,cfg,caseData);
    runId = compose("Run-%03d",k);
    path = fullfile(folder,runId+".csv");
    assert(~isfile(path),"Refusing to overwrite an existing trace: %s",path)
    writetable(trace,path)
    stamp = string(datetime("now",TimeZone="UTC",Format="yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"));
    row = table(runId,runSeed,scenario,result.Termination,height(trace), ...
        result.SimulatedSeconds,result.Return,result.Waypoints,result.FinalErrorM,stamp, ...
        VariableNames=["RunId","Seed","Scenario","Termination","Steps", ...
        "SimulatedSeconds","Return","Waypoints","FinalErrorM","TimestampUTC"]);
    if isempty(runs)
        runs = row;
    else
        runs = [runs;row]; %#ok<AGROW>
    end
    records(end+1) = struct("runId",runId,"seed",runSeed,"scenario",scenario,"caseData",caseData, ...
        "plan",plan,"termination",result.Termination); %#ok<AGROW>
    % Save after each completed episode, so an interrupted batch retains its log.
    writetable(runs,fullfile(folder,"runs-log.csv"))
    save(fullfile(folder,"random-runs.mat"),"cfg","seed","runs","records")
end

%% 3. Keep provenance and reward plots separate from validation evidence
writeRunMetadata(folder,struct("configuration",cfg,"batchSeed",seed,"runs",height(runs), ...
    "runSeeds",runs.Seed',"matlab",version,"computer",computer, ...
    "scenarioOrder","shuffled five-scenario decks; intentions may differ from outcomes"));
plotRandomRuns(folder,Show=options.Show);
added = records(first:last);
fprintf("%d scenario run(s) saved in %s\n",n,folder)
end
