cd('D:/University/Selected Topics in Robotics and AI MCT464/Reinforcement Learning Project/panda-waypoint-rl'); startup; addpath('tests/td3');
dDev = "D:\University\Selected Topics in Robotics and AI MCT464\Reinforcement Learning Project\panda-waypoint-rl\output\td3-dev-20261212-002232-392";
fprintf("G2START %s\n",datetime("now"));
%% Gate 2: reload, refusals, resume from every checkpoint against the uninterrupted run
r = checkTD3Checkpoints(dDev); fprintf("RESUMECHECK done, buffer %d\n",r.bufferLength);
s = td3_run_spec(dDev); s.budget = 1200; s.name = "gate2-warm"; s.resumeFrom = dDev;
dWarm = td3_train(s); w = jsondecode(fileread(fullfile(dWarm,"run.json"))); fprintf("WARM %s kind=%s\n",dWarm,w.resume.kind); disp(w.resume.missing)
%% Gate 2: background launch, stop request, resume from the stop checkpoint
dL = td3_launch(td3RunSpec("dev",name="gate2-stop",budget=6000,checkpointEvery=1000,traceEvery=5)); fprintf("LAUNCHED %s\n",dL);
t=tic; st = td3_run_state(dL);
while toc(t)<900 && st.globalSteps<1300 && ~any(string(st.status)==["failed","completed"]), pause(5); st = td3_run_state(dL); end
fprintf("BEFORESTOP status=%s steps=%d after %.0f s\n",st.status,st.globalSteps,toc(t));
td3_request_stop(dL); t2=tic;
while toc(t2)<300 && ~any(string(st.status)==["stopped","failed","completed","interrupted"]), pause(2); st = td3_run_state(dL); end
fprintf("STOPPED status=%s steps=%d stopLatency=%.1f s policy=%d\n",st.status,st.globalSteps,toc(t2),st.hasPolicy); disp(td3_checkpoints(dL))
pause(5); fprintf("WORKERALIVE %d\n",td3ProcessAlive(st.pid));
s = td3_run_spec(dL); s.resumeFrom = dL; dR = td3_train(s); w = jsondecode(fileread(fullfile(dR,"run.json")));
sr = td3_run_state(dR); fprintf("RESUMED %s kind=%s status=%s steps=%d\n",dR,w.resume.kind,sr.status,sr.globalSteps); disp(w.resume.missing)
checkTD3Telemetry(); disp(td3_list_runs())
fprintf("ALLDONE\n");
fprintf("G2END %s\n",datetime("now"));
