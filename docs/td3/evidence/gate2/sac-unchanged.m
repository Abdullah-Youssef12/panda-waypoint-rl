cd('D:/University/Selected Topics in Robotics and AI MCT464/Reinforcement Learning Project/panda-waypoint-rl'); startup;
addpath('C:/Users/ahmed medhat/AppData/Local/Temp/claude/s/808538791385/scratchpad/origta','-begin'); disp(which('train_agent'))
t=tic; dOld = train_agent("sac","smoke"); fprintf("SACOLD %s %.1f s\n",dOld,toc(t));
a = load(fullfile(dOld,"policy.mat")).agent;
b = load('output/sac-smoke-20261212-001918-918/policy.mat').agent;
fprintf("SACEQUAL %d over %d parameters\n",isequal(td3Weights(a),td3Weights(b)),numel(td3Weights(a)));
fprintf("SACDONE\n");
