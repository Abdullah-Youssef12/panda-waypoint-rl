function checkTD3FrozenOptions
% Short native checks only: no route generation, policy loading, rollout or worker launch.
cfg = projectConfig;
[seed,count] = td3EvaluationOptions(cfg);
assert(seed==cfg.tuningSeed && count==10)
for seed = 1201:1220
    [s,n] = td3EvaluationOptions(cfg,seed,50);
    assert(s==seed && n==50)
end
for seed = [cfg.evaluationSeed cfg.trainSeeds cfg.agentSeed]
    assert(refuses(@() td3EvaluationOptions(cfg,seed,10)))
end
for seed = [-1 Inf 1.5 2^32]
    assert(refuses(@() td3EvaluationOptions(cfg,seed,10)))
end
for count = [0 -1 1.5 Inf NaN]
    assert(refuses(@() td3EvaluationOptions(cfg,cfg.tuningSeed,count)))
end
t = table([1;0],[0.01;0.03],[1;3],[0.001;0.003], ...
    VariableNames=["Success","FinalErrorM","SimulatedSeconds","SquaredActionChangeRad2"]);
s = td3ValidationSummary(t);
assert(s.routes==2 && s.successes==1 && s.successRate==0.5)
assert(abs(s.FinalErrorM.mean-0.02)<1e-14 && abs(s.FinalErrorM.sd-sqrt(0.0002))<1e-14)
assert(s.SimulatedSeconds.mean==2 && abs(s.SquaredActionChangeRad2.mean-0.002)<1e-14)
t = repmat(t,500,1); s = td3ValidationSummary(t);
assert(s.routes==1000 && max(abs(s.successWilson95-[0.469069600368 0.530930399632]))<1e-10)
t.Success(:) = 0; s = td3ValidationSummary(t);
assert(s.successWilson95(1)<1e-15 && abs(s.successWilson95(2)-0.003826758486)<1e-10)
t.Success(:) = 1; s = td3ValidationSummary(t);
assert(s.successWilson95(2)>1-1e-15 && abs(s.successWilson95(1)-0.996173241514)<1e-10)
assert(refuses(@() td3ValidationSummary(t([],:))))
fprintf("PASS frozen options: default tuning seed/10; 20 fresh seeds x 50; reserved seeds refused; Wilson and per-route mean/SD\n")
end

function ok = refuses(f)
ok = false;
try
    f();
catch
    ok = true;
end
end
