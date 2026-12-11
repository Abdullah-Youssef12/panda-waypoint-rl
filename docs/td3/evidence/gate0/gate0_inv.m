cd('D:/University/Selected Topics in Robotics and AI MCT464/Reinforcement Learning Project/panda-waypoint-rl'); startup
disp(matlabroot); disp(version); v = ver; for k=1:numel(v), fprintf('VER|%s|%s|%s\n',v(k).Name,v(k).Version,v(k).Release); end
fprintf('LIC RL=%d DL=%d ROB=%d PAR=%d\n',license('test','Reinforcement_Learn_Toolbox'),license('test','Neural_Network_Toolbox'),license('test','Robotics_System_Toolbox'),license('test','Distrib_Computing_Toolbox'));
o = rlTrainingOptions; disp(properties(o))
disp(o)
try, l = rlDataLogger(); disp(class(l)); disp(properties(l)); catch e, disp(e.message), end
info = td3_inspect('C:/Users/ahmed medhat/AppData/Local/Temp/claude/s/808538791385/scratchpad/td3-options.json');
disp(info.options); disp(info.options.ExplorationModel); disp(info.options.TargetPolicySmoothModel); disp(info.greedyUntrained); disp(info.exploratoryUntrained); disp(info.actor); disp(info.critics(1))
