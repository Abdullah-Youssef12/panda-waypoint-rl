function td3Worker(runDir)
% Entry point of the background process started by td3_launch.
spec = load(fullfile(runDir,"spec.mat")).spec;
td3_train(spec,RunFolder=string(runDir));
end
