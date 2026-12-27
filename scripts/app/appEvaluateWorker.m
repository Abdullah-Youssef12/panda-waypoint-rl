function appEvaluateWorker(folder,runId,checkpoint)
% Runs in a background MATLAB. Tests one saved policy, or IK, on the 10 development routes (seed 201).
% No learning, no exploration noise and never the final routes.
folder = string(folder);
try
    root = string(fileparts(fileparts(fileparts(mfilename("fullpath")))));
    [controller,cfg,info] = appController(root,string(runId),string(checkpoint));
    model = pandaModel(cfg);
    cases = sampleCases(model,cfg,cfg.tuningSeed,10,3);
    save(fullfile(folder,"cases.mat"),"cases","cfg")
    rolloutCase(controller,model,cfg,cases(1));   % unrecorded, so start-up cost stays out of the timing
    evaluateCases({controller},info.name,model,cfg,cases,folder);
    writeRunMetadata(folder,struct("mode","app-test","configuration",cfg,"matlab",version, ...
        "computer",computer,"controllers",{{info}}));
catch problem
    writelines(problem.message,fullfile(folder,"error.txt"))
    rethrow(problem)
end
end
