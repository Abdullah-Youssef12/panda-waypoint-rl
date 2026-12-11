function spec = td3_run_spec(runDir)
% The validated spec a run was started with, ready to copy, edit or resume from.
arguments
    runDir (1,1) string
end
file = fullfile(runDir,"spec.mat");
assert(isfile(file),"td3:spec","No spec.mat in %s",runDir)
spec = load(file).spec;
end
