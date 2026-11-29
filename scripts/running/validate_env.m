function folder = validate_env(cfg)
% Check resets and task rules, then save scripted and random-policy evidence.
arguments
    cfg (1,1) struct = projectConfig
end

%% 1. Sample and check 20 real resets
model = pandaModel(cfg);
folder = makeRunFolder("validation");
fprintf("Sampling 20 validated routes...\n");
cases = sampleCases(model,cfg,cfg.validationSeed,20,3);
index = 0;
env = makeWaypointEnv(model,cfg,@nextCase);
validateEnvironment(env);
index = 0;
for k = 1:20
    obs = reset(env);
    assert(isequal(size(obs),[20 1]) && all(isfinite(obs)) && obs(11)==1 ...
        && obs(12)==0 && all(obs(14:20)==0) && obs(13)==1,"Invalid reset observation")
    assert(all(obs(1:7)==cases(k).q0) && pandaSafety(model,obs(1:7))=="", ...
        "Reset returned an invalid case")
end
resetRows = table(string({cases.id}).',true(20,1),[cases.samplingAttempt].', ...
    [cases.routeSteps].'+4*cfg.holdSteps, ...
    VariableNames=["CaseId","CollisionFree","SamplingAttempt","WitnessBudgetSteps"]);
resetRows = [resetRows,array2table([cases.q0].',VariableNames=compose("Q%d",1:7))];
writetable(resetRows,fullfile(folder,"resets.csv"))
save(fullfile(folder,"resets.mat"),"cases","cfg")

%% 2. Check transition rules and scripted episodes
[checks,fixtures] = checkTransactions(model,cfg,cases(1));
save(fullfile(folder,"safety-fixtures.mat"),"fixtures")
fprintf("Running scripted evidence...\n");
scriptedEvidence(model,cfg,cases(1),folder)
failureChecks = failureEvidence(model,cfg,cases(1),fixtures,folder);
checks = [checks;failureChecks];
writetable(checks,fullfile(folder,"test_results.csv"))


%% 3. Run the 30-case random baseline
% Separate streams prevent case sampling from consuming the random action sequence.
stream = RandStream("mt19937ar",Seed=cfg.baselineSeed+1);
randomPolicy = @(~,~)cfg.maxIncrement.*(2*rand(stream,7,1)-1);
fprintf("Sampling 30 baseline routes...\n");
baseline = sampleCases(model,cfg,cfg.baselineSeed,30,3);
[rows,~] = evaluateCases({randomPolicy},"Random",model,cfg,baseline,folder);
save(fullfile(folder,"cases.mat"),"cases","baseline","cfg")

%% 4. Save provenance and account for every outcome
writeRunMetadata(folder,struct("configuration",cfg,"matlab",version,"computer",computer, ...
    "validResets",20,"incrementClipping",true,"jointLimitTermination",true, ...
    "collisionTermination",true,"scriptedTraces",4,"baselineCases",height(rows), ...
    "baselineSuccessRate",mean(rows.Success),"baselineMeanReturn",mean(rows.Return)));
outcomes = [sum(rows.Success),sum(rows.JointLimit),sum(rows.Collision),sum(rows.Termination=="timeout")];
assert(height(rows)==30 && sum(outcomes)==30 && all(isfinite(rows.Return)));
writetable(table(["success";"joint_limit";"self_collision";"timeout"],outcomes.', ...
    VariableNames=["Outcome","Count"]),fullfile(folder,"outcomes.csv"))
fprintf("20 valid resets; clipping and both constraint checks passed; 4 scripted traces passed.\n")
fprintf("Random policy: %d/%d successes, mean return %.3f\n", ...
    sum(rows.Success),height(rows),mean(rows.Return))

    function out = nextCase
        index = mod(index,20)+1;
        out = cases(index);
    end
end
