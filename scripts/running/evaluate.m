function folder = evaluate(mode,sacPath,td3Path)
% Compare frozen controllers on tuning or final cases, or check the IK baseline.
arguments
    mode (1,1) string {mustBeMember(mode,["tuning","final","ik-smoke"])}
    sacPath (1,1) string = ""
    td3Path (1,1) string = ""
end

%% 1. Load a development or assessed setup
if mode=="ik-smoke"
    cfg = projectConfig;
else
    sac = load(sacPath,"agent","metadata");
    cfg = sac.metadata.configuration;
end
model = pandaModel(cfg);
folder = makeRunFolder(mode);

%% 2. Choose shared cases and frozen controllers
switch mode
    case "tuning"
        cases = sampleCases(model,cfg,cfg.tuningSeed,10,3);
        controllers = {frozenController(sac.agent)};
        names = "SAC";
    case "final"
        td3 = load(td3Path,"agent","metadata");
        assert(cfg.approved && sac.metadata.mode=="assessed" && td3.metadata.mode=="assessed", ...
            "Final evaluation requires two assessed checkpoints")
        assert(sac.metadata.method=="sac" && td3.metadata.method=="td3" ...
            && isequal(cfg,td3.metadata.configuration) ...
            && isequal(sac.metadata.stageSteps,td3.metadata.stageSteps), ...
            "The two checkpoints must use the same approved setup and step budget")
        % Reusing a seed is not enough if the shared environment changed after training.
        currentSource = sharedSourceFingerprint;
        assert(currentSource==sac.metadata.sharedSource && currentSource==td3.metadata.sharedSource, ...
            "Training and final evaluation must use matching shared environment code")
        cases = sampleCases(model,cfg,cfg.evaluationSeed,30,3);
        controllers = {frozenController(sac.agent),frozenController(td3.agent),makeIKController(model)};
        names = ["SAC","TD3","IK"];
    case "ik-smoke"
        cases = sampleCases(model,cfg,cfg.tuningSeed,3,3);
        controllers = {makeIKController(model)};
        names = "IK";
end

%% 3. Save cases, comparisons and metadata
save(fullfile(folder,"cases.mat"),"cases","cfg")
[~,summary] = evaluateCases(controllers,names,model,cfg,cases,folder);
metadata = struct("mode",mode,"configuration",cfg,"matlab",version,"computer",computer);
if mode~="ik-smoke"
    metadata.sac = sac.metadata;
end
if mode=="final"
    metadata.td3 = td3.metadata;
end
writeRunMetadata(folder,metadata)
disp(summary)
end
