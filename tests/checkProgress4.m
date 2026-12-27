function checkProgress4(part)
% Check the shared reward, short starts, agent interfaces and route banks.
arguments
    part (1,1) string {mustBeMember(part,["task","agents","routes"])}
end
cfg = projectConfig;
model = pandaModel(cfg);
switch part
    case "task"
        checkTask(model,cfg)
    case "agents"
        checkAgents(model,cfg)
    case "routes"
        checkRoutes(model,cfg)
end
fprintf("Progress 4 %s checks passed.\n",part)
end

function checkTask(model,cfg)
%% Reward weights by hand, away from and near a joint limit
assert(cfg.reward.progressPerMetre==50 && cfg.reward.waypoint==10)
stream = RandStream("mt19937ar",Seed=77);
[cases,~] = curriculumBank(model,cfg,77,2,6);
assert(limitPenalty(cfg.startCenter,model,cfg)==0,"The nominal start must not be penalized")
near = cfg.startCenter;
near(4) = model.lower(4)+0.15;
assert(abs(limitPenalty(near,model,cfg)-0.5*(1-0.15/0.3)^2)<1e-12)
near(4) = model.lower(4);
assert(abs(limitPenalty(near,model,cfg)-0.5)<1e-12)
[~,s] = taskReset(model,cases(1),cfg);
%% The shown clock falls to its floor, then stops; the true step count is untouched
shown = zeros(1,4); counts = [0 40 100 399];
for k = 1:4
    s.steps = counts(k); o = taskObservation(s,cfg); shown(k) = o(13);
end
assert(all(abs(shown-[1 0.9 0.75 0.75])<1e-12),"Wrong time-remaining input")
[~,~,done,last] = taskStep(zeros(7,1),s,model,cfg);
assert(done && last.reason=="timeout" && last.steps==400,"The true time limit must not change")
[~,s] = taskReset(model,cases(1),cfg);
s.q = cfg.startCenter; s.q(4) = model.lower(4)+0.2;
assert(pandaSafety(model,s.q)=="","Near-limit fixture must be safe")
s.position = pandaPose(model,s.q);
s.targets = repmat(s.position+[0.06;0;0],1,4);
s.previous = 0.002*ones(7,1);
move = [0.003;-0.004;0.002;-0.01;0.001;0.005;0];
q = s.q+move;
gap = min(q-model.lower,model.upper-q);
expected = 50*(0.06-norm(s.targets(:,1)-pandaPose(model,q)))-0.01*sum((move-0.002).^2)-0.01 ...
    -0.5*sum(max(0,1-gap/0.3).^2);
[~,reward] = taskStep(move,s,model,cfg);
assert(abs(reward-expected)<1e-12,"Near-limit reward mismatch")

%% Starts at waypoints 3 and 4 keep the terminal rule and the clock
for first = 3:4
    [obs,s] = startAtWaypoint(model,cases(2),cfg,first,80);
    assert(s.active==first && obs(11)==first && s.steps==80 && abs(obs(13)-0.8)<1e-12)
    assert(isequal(s.q,cases(2).witness(:,first)) && s.completed==0 && s.dwell==0)
    s.targets(:,first:4) = repmat(s.position,1,5-first);
    for k = 1:10*(5-first)
        [~,~,done,s] = taskStep(zeros(7,1),s,model,cfg);
        assert(done==(k==10*(5-first)),"Episode ended at the wrong hold")
    end
    assert(s.reason=="success" && s.completed==5-first && s.steps==80+10*(5-first))
end
% A break after nine intervals needs ten new ones. Success still wins on step 400.
[~,s] = startAtWaypoint(model,cases(3),cfg,4,0);
s.targets(:,4) = s.position; s.dwell = 9;
s.targets(1,4) = s.targets(1,4)+0.03;
[~,~,done,s] = taskStep(zeros(7,1),s,model,cfg);
assert(~done && s.dwell==0)
s.targets(:,4) = s.position; s.steps = 390;
for k = 1:10
    [~,~,done,s] = taskStep(zeros(7,1),s,model,cfg);
end
assert(done && s.steps==400 && s.reason=="success")
% Skipping the repeated route check must not change a reset.
[a,sa] = startAtWaypoint(model,cases(4),cfg,3,20,true);
[b,sb] = startAtWaypoint(model,cases(4),cfg,3,20,false);
assert(isequal(a,b) && isequal(sa,sb))
assert(rand(stream)>=0)
end

function checkAgents(model,cfg)
%% Both agents share every common setting, input transform and transition
[cases,~] = curriculumBank(model,cfg,78,1,2);
env = makeWaypointEnv(model,cfg,@()cases(1));
rng(5,"twister"); sac = makeSAC(env,cfg,model);
rng(5,"twister"); td3 = makeTD3(env,cfg,model);
for name = ["DiscountFactor","MiniBatchSize","NumWarmStartSteps","ExperienceBufferLength", ...
        "TargetSmoothFactor","LearningFrequency","MaxMiniBatchPerEpoch","NumEpoch","NumStepsToLookAhead"]
    assert(isequal(sac.AgentOptions.(name),td3.AgentOptions.(name)),"%s differs",name)
end
assert(cfg.learner.learnEvery==cfg.learner.batchesPerLearn)
expected = observationScaling(model,cfg);
assert(all(expected.scale(8:10)==0.10))
for agent = {sac,td3}
    agent = agent{1}; %#ok<FXSET>
    o = agent.AgentOptions;
    assert(o.ActorOptimizerOptions.LearnRate==3e-4 && o.ActorOptimizerOptions.L2RegularizationFactor==0)
    for k = 1:2
        assert(o.CriticOptimizerOptions(k).LearnRate==3e-4 && o.CriticOptimizerOptions(k).L2RegularizationFactor==0)
    end
    for part = [{getActor(agent)},num2cell(getCritic(agent))]
        net = getModel(part{1});
        layers = net.Layers;
        in = layers(arrayfun(@(l)isa(l,"nnet.cnn.layer.FeatureInputLayer") && l.InputSize==20,layers));
        assert(max(abs(double(in.Mean(:))-expected.center))<1e-6 ...
            && max(abs(double(in.StandardDeviation(:))-expected.scale))<1e-6,"Input scaling differs")
        assert(nnz(arrayfun(@(l)isa(l,"nnet.cnn.layer.LeakyReLULayer"),layers))==2)
    end
    % The network's own scaling must equal scaling by hand.
    obs = expected.center+0.3*expected.scale;
    actor = getModel(getActor(agent));
    first = actor.Layers(2);
    hand = double(first.Weights)*(0.3*ones(20,1))+double(first.Bias);
    seen = double(extractdata(forward(actor,dlarray(single(obs.'),"BC"),Outputs=first.Name)));
    assert(max(abs(seen(:)-hand))<1e-4,"Observation scaling is not applied exactly once")
    % Exploration must stay inside the normalized action range stored in replay.
    agent.UseExplorationPolicy = true;
    for k = 1:200
        a = getAction(agent,{obs});
        assert(all(abs(a{1})<=1+1e-6),"Exploration action leaves [-1,1]")
    end
    % Frozen action in radians equals 0.01 times the greedy policy, before and after saving.
    controller = frozenController(agent,cfg);
    greedy = getAction(getGreedyPolicy(agent),{obs});
    assert(max(abs(controller(obs,[])-0.01*double(greedy{1})))<1e-9)
    policy = getGreedyPolicy(agent);
    file = string(tempname)+".mat";
    save(file,"policy")
    loaded = load(file);
    delete(file)
    again = frozenController(loaded.policy,cfg);
    assert(isequal(getLearnableParameters(policy),getLearnableParameters(loaded.policy)),"Reload changed the weights")
    % Repeated calls to one policy already differ by about 4e-11 rad in single precision.
    assert(max(abs(controller(obs,[])-again(obs,[])))<1e-9,"Reload changed the action")
end
unit = [0.5;-0.5;1;-1;0.25;0;0.1];
reset(env);
[obs,reward,done] = step(env,unit);
[~,s] = taskReset(model,cases(1),cfg);
[o2,r2,d2,s2] = taskStep(0.01*unit,s,model,cfg);
assert(isequal(obs,o2) && reward==r2 && done==d2 && max(abs(s2.clipped-0.01*unit))<1e-15)
end

function checkRoutes(model,cfg)
%% Seed 201 routes still match the archived Progress 3 routes
root = fileparts(fileparts(mfilename("fullpath")));
file = fullfile(fileparts(root),"panda-waypoint-sac-publish","sac","progress3","seed201","routes.csv");
now = sampleCases(model,cfg,cfg.tuningSeed,10,3);
if isfile(file)
    old = readtable(file);
    numeric = old{:,vartype("numeric")};
    for k = 1:10
        wanted = [now(k).q0;now(k).targets(:)];
        assert(all(arrayfun(@(v)any(abs(numeric(k,:)-v)<1e-9),wanted)),"Seed 201 route %d changed",k)
    end
else
    warning("Archived seed 201 routes not found; comparison skipped")
end
%% Short routes obey their ranges and never repeat development or tuning starts
for stage = 1:2
    [cases,starts] = curriculumBank(model,cfg,900+stage,stage,12);
    first = 5-stage;
    legs = cfg.curriculumLegs(stage,:);
    for k = 1:12
        points = [pandaPose(model,cases(k).witness(:,first)),cases(k).targets(:,first:4)];
        d = vecnorm(diff(points,1,2));
        assert(all(d>=legs(1)-1e-12 & d<=legs(2)+1e-12))
        assert(~any(arrayfun(@(c)isequal(c.q0,cases(k).q0),now)))
    end
    assert(all(starts(:,2)==first) && min(starts(:,3))==0 && max(starts(:,3))==80*(first-1))
end
end
