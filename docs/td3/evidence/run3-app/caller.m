W = "D:/University/Selected Topics in Robotics and AI MCT464/Reinforcement Learning Project/panda-waypoint-rl";
cd(W); startup
spec = td3RunSpec("smoke",name="detach-smoke-600");
runDir = td3_launch(spec);
info = sprintf("caller=%d\nrunDir=%s\nworker=%s\n",feature("getpid"),runDir,strtrim(fileread(fullfile(runDir,"worker.pid"))));
writelines(info,"C:/Users/ahmed medhat/AppData/Local/Temp/claude/s/808538791385/scratchpad/caller.info")
fprintf("%s",info); pause(900)   % stay alive until killed
