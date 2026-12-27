function folder = evaluate(mode,sacPolicy,td3Policy)
% Compare frozen SAC, TD3 and IK on the same routes.
% tuning: 10 routes, seed 201. ik: IK alone on tuning routes. final: 30 sealed routes, seed 301.
arguments
    mode (1,1) string {mustBeMember(mode,["tuning","ik","final"])}
    sacPolicy (1,1) string = ""
    td3Policy (1,1) string = ""
end

%% 1. Load the frozen controllers
cfg = projectConfig;
model = pandaModel(cfg);
[ik,ikReport] = makeIKController(model);
controllers = {ik};
names = "IK";
info = {};
if mode~="ik"
    [sac,info{1}] = loadFrozen(sacPolicy,cfg);
    [td3,info{2}] = loadFrozen(td3Policy,cfg);
    assert(info{1}.method=="sac" && info{2}.method=="td3","Pass the SAC policy first, then TD3")
    assert(isequal(info{1}.metadata.stageSteps,info{2}.metadata.stageSteps) ...
        && isequal(info{1}.metadata.stageSeeds,info{2}.metadata.stageSeeds) ...
        && info{1}.metadata.agentSeed==info{2}.metadata.agentSeed, ...
        "The two agents must share the same budget and seeds")
    controllers = {sac,td3,ik};
    names = ["SAC","TD3","IK"];
end

%% 2. Open the sealed routes only after approval and an unchanged freeze
if mode=="final"
    assert(cfg.approved,"The final routes are sealed until the team approves the configuration")
    root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
    freeze = jsondecode(fileread(fullfile(root,"output","freeze.json")));
    assert(freeze.sac==info{1}.sha256 && freeze.td3==info{2}.sha256 ...
        && freeze.ik==fileHash(which("makeIKController")) ...
        && freeze.source==sharedSourceFingerprint,"A controller changed after the freeze")
    assert(isempty(dir(fullfile(root,"output","final-*"))),"The final evaluation already ran")
    assert(all(cellfun(@(i)ismember(i.metadata.mode,["main","assessed"]),info)), ...
        "Final evaluation needs full-budget runs")
    cases = sampleCases(model,cfg,cfg.evaluationSeed,30,3);
else
    cases = sampleCases(model,cfg,cfg.tuningSeed,10,3);
end

%% 3. Run every controller on every route and save all records
folder = makeRunFolder(mode);
save(fullfile(folder,"cases.mat"),"cases","cfg")
% One unrecorded tuning route each, so MATLAB start-up cost does not enter the timing.
warmup = sampleCases(model,cfg,cfg.tuningSeed,1,3);
for k = 1:numel(controllers)
    rolloutCase(controllers{k},model,cfg,warmup);
end
before = ikReport();
[results,summary] = evaluateCases(controllers,names,model,cfg,cases,folder);
assert(height(results)==numel(controllers)*numel(cases),"Missing trials")
after = ikReport();
for name = string(fieldnames(after)).'
    after.(name) = after.(name)-before.(name);
end
writeRunMetadata(folder,struct("mode",mode,"configuration",cfg,"matlab",version, ...
    "computer",computer,"processor",getenv("PROCESSOR_IDENTIFIER"), ...
    "threads",maxNumCompThreads,"ikSolver",after,"controllers",{info}));
disp(summary)
end
