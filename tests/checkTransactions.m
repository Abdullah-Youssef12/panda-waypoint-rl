function [checks,fixtures] = checkTransactions(model,cfg,caseData)
% Exercise safety, dwell, reward and termination rules with explicit fixtures.

%% 1. Reset and clipping checks
fixtures = struct;
checks = table(strings(0,1),strings(0,1),strings(0,1), ...
    VariableNames=["TestId","Status","Evidence"]);
[obs,initial] = taskReset(model,caseData,cfg);
assert(isequal(size(obs),[20 1]) && all(isfinite(obs)));
assert(isequal(obs(1:7),initial.q) && isequal(obs(8:10),initial.targets(:,1)-initial.position));
assert(isequal(obs(11:13),[1;0;1]) && all(obs(14:20)==0));
record("R01-R03","20-value reset and zero task memory; real FK witness case")

s = initial;
a = [0.02;-0.02;0.005;-0.005;0;0.01;-0.01];
[~,~,~,next] = taskStep(a,s,model,cfg);
assert(isequal(next.clipped,[0.01;-0.01;0.005;-0.005;0;0.01;-0.01]));
record("M03","Mixed independent clipping")


%% 2. Dwell, boundary and terminal checks
% Controlled task-state fixtures isolate dwell and reward rules from sampling.
s.targets = repmat(s.position,1,4);
for k = 1:9
    [~,reward,done,s] = taskStep(zeros(7,1),s,model,cfg);
    assert(~done && s.dwell==k && s.completed==0);
    assert(abs(reward-(cfg.reward.hold-cfg.reward.stepCost))<1e-12);
end
[o,reward,done,s] = taskStep(zeros(7,1),s,model,cfg);
assert(~done && s.active==2 && s.dwell==0 && s.completed==1 && s.waypointEvent==1);
assert(abs(reward-(cfg.reward.hold+cfg.reward.waypoint-cfg.reward.stepCost))<1e-12);
assert(o(11)==2 && o(12)==0);
record("R09-R12","Nine then ten intervals; one target per interval with overlapping logic targets")

s = initial;
s.targets(:,1) = s.position+[0.0201;0;0];
s.dwell = 5;
[~,~,~,s] = taskStep(zeros(7,1),s,model,cfg);
assert(s.dwell==0 && s.holdEvent==0);
record("R05-R08","Outside tolerance clears interrupted dwell")
s = initial;
s.targets(:,1) = s.position+[0.02;0;0];
% Tolerance comparison uses floating point distances without an added margin.
distance = norm(s.targets(:,1)-s.position);
[~,~,~,s] = taskStep(zeros(7,1),s,model,cfg);
assert(s.holdEvent==double(distance<=cfg.positionTolerance));
record("R07","Exact constructed boundary compared using measured IEEE distance")

s = initial;
s.targets(:,1) = s.position+[0.1;0;0];
s.steps = 398;
[~,~,done,s] = taskStep(zeros(7,1),s,model,cfg);
assert(~done && s.steps==399);
[~,reward,done,s] = taskStep(zeros(7,1),s,model,cfg);
assert(done && s.reason=="timeout" && s.timeoutEvent==1);
assert(abs(reward+cfg.reward.stepCost+cfg.reward.timeout)<1e-12);
record("R16","Incomplete step 400 times out")

s = initial;
s.active = 4; s.completed = 3; s.dwell = 9; s.steps = 399;
s.targets(:,4) = s.position;
[o,reward,done,s] = taskStep(zeros(7,1),s,model,cfg);
assert(done && s.reason=="success" && s.completed==4 && s.active==4 && s.dwell==10);
assert(o(11)==4 && o(12)==1 && o(13)==0 && s.timeoutEvent==0);
assert(abs(reward-(cfg.reward.hold+cfg.reward.waypoint+cfg.reward.success-cfg.reward.stepCost))<1e-12);
record("R17","Final completion wins at step 400; valid terminal observation")
rejected = false;
try
    taskStep(zeros(7,1),s,model,cfg);
catch
    rejected = true;
end
assert(rejected);
record("R19","Post-terminal step rejected")

s = initial;
s.q(1) = model.upper(1)-cfg.maxIncrement(1)/2;
assert(pandaSafety(model,s.q)=="","Joint-limit fixture must start in a valid pose")
s.position = pandaPose(model,s.q);
s.steps = 399; s.active = 4; s.completed = 3; s.dwell = 9;
s.targets(:,4) = s.position;
qBefore = s.q; pBefore = s.position;
fixtures.jointLimitSafe = s.q;
fixtures.jointLimitCandidate = s.q+[cfg.maxIncrement(1);zeros(6,1)];
[o,reward,done,s] = taskStep([cfg.maxIncrement(1);zeros(6,1)],s,model,cfg);
assert(done && s.reason=="joint_limit" && reward==-cfg.reward.failure);
assert(isequal(s.q,qBefore) && isequal(s.position,pBefore) && all(s.previous==0));
assert(s.completed==3 && s.waypointEvent==0 && s.timeoutEvent==0 && all(isfinite(o)));
record("M04-R18","Real joint-limit failure overrides completion and timeout; pose unchanged")


%% 3. Locate a real self-collision boundary
stream = RandStream("mt19937ar",Seed=52);
found = false;
for k = 1:2000
    colliding = model.lower+(model.upper-model.lower).*rand(stream,7,1);
    if pandaSafety(model,colliding)=="self_collision"
        found = true;
        break
    end
end
assert(found,"Could not locate real collision fixture")
safe = caseData.q0;
for k = 1:30
    mid = (safe+colliding)/2;
    if pandaSafety(model,mid)==""
        safe = mid;
    else
        colliding = mid;
    end
end
assert(all(abs(colliding-safe)<=cfg.maxIncrement) && pandaSafety(model,safe)=="");
fixtures.collisionSafe = safe;
fixtures.collisionCandidate = colliding;
s = initial; s.q = safe; s.position = pandaPose(model,safe);
[~,reward,done,s] = taskStep(colliding-safe,s,model,cfg);
assert(done && s.reason=="self_collision" && reward==-cfg.reward.failure);
assert(isequal(s.q,safe) && all(s.previous==0));
record("M05","Real model collision candidate from a safe endpoint; exclusive failure reward")


%% 4. Check arrival, inactive targets and invalid cases
% Outside-to-inside uses a real safe increment and credits no arrival interval.
s = initial;
a = 0.005*ones(7,1);
pNew = pandaPose(model,s.q+a);
direction = (pNew-s.position)/norm(pNew-s.position);
s.targets(:,1) = s.position+direction*(0.02+norm(pNew-s.position)/2);
assert(pandaSafety(model,s.q+a)=="");
[~,~,~,s] = taskStep(a,s,model,cfg);
assert(s.error<0.02 && s.dwell==0 && s.holdEvent==0);
record("R06","Real outside-to-inside transition earns no hold credit")

s = initial;
s.targets(:,2) = s.position;
s.targets(:,1) = s.position+[0.1;0;0];
[~,~,~,s] = taskStep(zeros(7,1),s,model,cfg);
assert(s.active==1 && s.completed==0 && s.holdEvent==0);
record("R13","Visiting inactive target earns no credit")

bad = caseData;
bad.targets(1,1) = cfg.workspaceMax(1)+0.1;
rejected = false;
try
    taskReset(model,bad,cfg);
catch
    rejected = true;
end
assert(rejected);
bad = caseData; bad.witness(:,2) = bad.witness(:,2)+0.1;
rejected = false;
try
    taskReset(model,bad,cfg);
catch
    rejected = true;
end
assert(rejected);
record("R02","Reset rejects out-of-box targets and mismatched route witnesses")

s = initial;

%% 5. Recompute rewards independently
for k = 1:40
    a = 0.001*sin((1:7)'+k);
    old = s;
    [~,reward,done,s] = taskStep(a,s,model,cfg);
    if s.reason=="joint_limit" || s.reason=="self_collision"
        expected = -cfg.reward.failure;
    else
        before = norm(old.targets(:,old.active)-old.position);
        after = norm(old.targets(:,old.active)-s.position);
        w = cfg.reward;
        expected = w.progressPerMetre*(before-after)+w.hold*s.holdEvent ...
            +w.waypoint*s.waypointEvent+w.success*s.successEvent ...
            -w.actionChange*sum((s.previous-old.previous).^2)-w.stepCost-w.timeout*s.timeoutEvent;
    end
    assert(abs(reward-expected)<1e-12);
    if done
        break
    end
end
record("R14-R15","Independent old-target reward recomputation on real FK transitions")
s = initial; s.targets(:,1) = s.position; s.targets(:,2) = s.position+[0.1;0;0];
s.dwell = 9;
[o,reward,done,s] = taskStep(zeros(7,1),s,model,cfg);
assert(~done && s.active==2 && norm(o(8:10)-[0.1;0;0])<1e-12);
assert(abs(reward-(cfg.reward.hold+cfg.reward.waypoint-cfg.reward.stepCost))<1e-12);
record("R14","Switch uses old target for reward and new target for observation")

s = initial; s.q(1) = model.lower(1)+cfg.maxIncrement(1)/2;
assert(pandaSafety(model,s.q)=="");
s.position = pandaPose(model,s.q); qBefore = s.q;
[~,reward,done,s] = taskStep([-cfg.maxIncrement(1);zeros(6,1)],s,model,cfg);
assert(done && s.reason=="joint_limit" && reward==-cfg.reward.failure && isequal(s.q,qBefore));
record("M04-lower","Lower joint boundary rejects movement")

short = cfg; short.maxSteps = 39;
rejected = false;
try
    taskReset(model,caseData,short);
catch
    rejected = true;
end
assert(rejected);
record("R02-budget","Reset rejects route exceeding available travel plus 40 hold intervals")

    function record(id,evidence)
        checks(end+1,:) = {id,"PASS",evidence};
    end
end
