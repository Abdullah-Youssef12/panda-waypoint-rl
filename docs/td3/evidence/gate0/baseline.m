cd('D:/University/Selected Topics in Robotics and AI MCT464/Reinforcement Learning Project/panda-waypoint-rl'); startup
cfg = projectConfig; t0=tic;
try, f = validate_env(cfg); fprintf('RESULT validate_env PASS %s (%.1fs)\n',f,toc(t0)); catch e, fprintf('RESULT validate_env FAIL %s\n',getReport(e)); end
t0=tic; try, f = checkAgentInterfaces(cfg); fprintf('RESULT checkAgentInterfaces PASS %s (%.1fs)\n',string(f),toc(t0)); catch e, fprintf('RESULT checkAgentInterfaces FAIL %s\n',getReport(e)); end
t0=tic; try, checkRobotSetup(cfg); fprintf('RESULT checkRobotSetup PASS (%.1fs)\n',toc(t0)); catch e, fprintf('RESULT checkRobotSetup FAIL %s\n',getReport(e)); end
t0=tic; try, checkRunEvidence; fprintf('RESULT checkRunEvidence PASS (%.1fs)\n',toc(t0)); catch e, fprintf('RESULT checkRunEvidence FAIL %s\n',getReport(e)); end
fprintf('SHAREDSOURCE %s\n',sharedSourceFingerprint);
