function folder = validate_env(cfg)
arguments
    cfg (1,1) struct = projectConfig
end
model = pandaModel(cfg);
folder = makeRunFolder("validation");
cases = sampleCases(model,cfg,cfg.validationSeed,20,3);
index = 0;
env = makeWaypointEnv(model,cfg,@nextCase);
index = 0;
for k = 1:20
    obs = reset(env);
    assert(isequal(size(obs),[32 1]) && all(isfinite(obs)) && all(obs(20:23)==[1;0;0;0]) ...
        && obs(24)==0 && all(obs(25:31)==0) && obs(32)==1,"Invalid reset observation")
    assert(all(obs(1:7)==cases(k).q0) && pandaSafety(model,obs(1:7))=="", ...
        "Reset returned an invalid case")
end
writetable(table(string({cases.id}).',true(20,1), ...
    VariableNames=["CaseId","CollisionFree"]),fullfile(folder,"resets.csv"))
checkTransactions(model,cfg,cases(1))
scriptedEvidence(model,cfg,cases(1),folder)

stream = RandStream("mt19937ar",Seed=cfg.baselineSeed+1);
randomPolicy = @(~,~)cfg.maxIncrement.*(2*rand(stream,7,1)-1);
baseline = sampleCases(model,cfg,cfg.baselineSeed,30,3);
[rows,~] = evaluateCases({randomPolicy},"Random",model,cfg,baseline,folder);
save(fullfile(folder,"cases.mat"),"cases","baseline","cfg")
writeRunMetadata(folder,struct("configuration",cfg,"matlab",version,"computer",computer, ...
    "validResets",20,"incrementClipping",true,"jointLimitTermination",true, ...
    "collisionTermination",true,"scriptedTraces",2,"baselineCases",height(rows), ...
    "baselineSuccessRate",mean(rows.Success),"baselineMeanReturn",mean(rows.Return)));
fprintf("20 valid resets; clipping and both constraint checks passed; 2 scripted traces passed.\n")
fprintf("Random policy: %d/%d successes, mean return %.3f\n", ...
    sum(rows.Success),height(rows),mean(rows.Return))

    function out = nextCase
        index = mod(index,20)+1;
        out = cases(index);
    end
end
