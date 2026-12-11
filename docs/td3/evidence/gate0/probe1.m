cd('D:/University/Selected Topics in Robotics and AI MCT464/Reinforcement Learning Project/panda-waypoint-rl'); startup
cfg = projectConfig; model = pandaModel(cfg);
cases = sampleCases(model,cfg,cfg.trainSeeds(1),1,1);
env = makeWaypointEnv(model,cfg,@()cases(1));
rng(401,"twister"); agent = makeTD3(env,cfg);
ep = getExplorationPolicy(agent); disp(class(ep)); 
[obs,state] = taskReset(model,cases(1),cfg); A=zeros(7,200);
for k=1:200, a = getAction(ep,{obs}); A(:,k)=a{1}; [obs,~,d,state]=taskStep(A(:,k),state,model,cfg); if d, break, end, end
A=A(:,1:k); fprintf('EXPLORE steps=%d maxabs=%.4g fracAtBound=%.3f meanabs=%.4g reason=%s\n',k,max(abs(A),[],'all'),mean(abs(A)>=0.0099,'all'),mean(abs(A),'all'),state.reason);
% try stop criteria values
try, o = rlTrainingOptions(StopTrainingCriteria="custom",StopTrainingValue=@(info) false); disp(o.StopTrainingCriteria); catch e, disp("CUSTOMSTOP: "+e.message), end
try, o = rlTrainingOptions(StopTrainingCriteria=@(info) false); disp(o.StopTrainingCriteria); catch e, disp("FHSTOP: "+e.message), end
% logger probe
logDir = fullfile(tempdir,"td3probe"+string(randi(1e6))); 
lg = rlDataLogger(); lg.LoggingOptions.LoggingDirectory = logDir; disp(lg.LoggingOptions)
global LEARN EPI
LEARN = {}; EPI = {};
lg.AgentLearnFinishedFcn = @(d) learnFcn(d);
lg.EpisodeFinishedFcn = @(d) epiFcn(d);
opts = rlTrainingOptions(MaxEpisodes=600,MaxStepsPerEpisode=400,StopTrainingCriteria="GlobalStepCount",StopTrainingValue=600,Verbose=false,Plots="none",SimulationStorageType="none");
t=tic; stats = train(agent,env,opts,Logger=lg); el=toc(t);
fprintf('TRAIN wall=%.2f s, steps=%d, eps=%d\n',el,sum(stats.EpisodeSteps),numel(stats.EpisodeSteps));
disp(properties(stats)); disp(stats.EpisodeSteps(:)')
fprintf('LEARN calls=%d\n',numel(LEARN)); if ~isempty(LEARN), disp(LEARN{1}); disp(LEARN{end}); end
fprintf('EPI calls=%d\n',numel(EPI)); if ~isempty(EPI), disp(EPI{1}); end
try, disp(stats.TrainingOptions.StopTrainingCriteria), catch, end
try, disp(stats.Information), catch e, disp(e.message), end
function out = learnFcn(d), global LEARN, LEARN{end+1} = d; out = []; end
function out = epiFcn(d), global EPI, EPI{end+1} = d; out = []; end
