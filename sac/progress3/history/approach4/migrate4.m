function migrate4
[agent,metadata,model,bank,gate,~,L,root]=setup4;
cfg=metadata.configuration;
assert(cfg.dt==.05 && cfg.holdSteps==10 && cfg.maxSteps==400 && cfg.positionTolerance==.02 && all(cfg.maxIncrement==.01))
[~,st]=taskReset(model,gate(1),cfg);
raw=zeros(20,401);
for j=0:400
    st.steps=j;
    raw(:,j+1)=taskObservation(st,cfg);
end
z=timeAwareV1(raw,1.6);
assert(max(abs(diff(z(13,:))+1/400))<1e-14)
for j=1:401
    assert(isequal(z(:,j),timeAwareV1(raw(:,j),1.6)))
end
warning('off','MATLAB:structOnObject')
orig=saveobj(agent);
x=allExperiences(agent.ExperienceBuffer);
ends=cumsum(L.Steps);
assert(isequal(find([x.IsDone])',ends))
disp("Verified all logged boundaries")
c=[x.Observation]; a=[c{:}]; c=[x.NextObservation]; b=[c{:}]; c=[x.Action]; u=[c{:}];
assert(max(abs(u),[],'all')<=1.000001 && max(abs(a(13,:)-b(13,:)-1/400))<1e-8)
d=max(-1,min(u,1)).*cfg.maxIncrement;
bad=false(1,numel(x)); bad(ends(ismember(L.Termination,["joint_limit","self_collision"])))=true;
d(:,bad)=0;
assert(max(abs(d-b(14:20,:)),[],'all')<1e-7 && max(abs(a(1:7,:)+d-b(1:7,:)),[],'all')<1e-6)
before=vecnorm(a(8:10,:)); after=vecnorm(b(8:10,:));
switches=find(a(11,:)~=b(11,:));
for k=switches
    assert(b(11,k)==a(11,k)+1)
    after(k)=norm(a(8:10,k)+pandaPose(model,a(1:7,k))-pandaPose(model,b(1:7,k)));
end
held=before<=.02 & after<=.02 & ~bad;
advance=held & a(12,:)>.89;
success=advance & a(11,:)==4;
timeout=b(13,:)<1e-7 & ~success & ~bad;
assert(isequal(find(success),ends(L.Termination=="success")') && isequal(find(timeout),ends(L.Termination=="timeout")'))
w=cfg.reward;
pred=w.progressPerMetre*(before-after)+w.hold*held+w.waypoint*advance+w.success*success-w.actionChange*sum((d-a(14:20,:)).^2)-w.stepCost-w.timeout*timeout;
pred(bad)=-w.failure;
gap=max(abs(pred-[x.Reward]));
fprintf("Reward max gap %.9g\n",gap)
assert(gap<1e-5)
assert(isequal(find(advance & ~success),switches))
for i=1:height(L)
    k=ends(i)-L.Steps(i)+1;
    route=bank(string({bank.id})==erase(L.CaseId(i),"-fourth"));
    assert(a(11,k)==L.InitialWaypoint(i))
    if L.InitialWaypoint(i)==1
        assert(max(abs(a(1:7,k)-route.q0))<1e-6)
    end
    assert(norm(a(8:10,k)+pandaPose(model,a(1:7,k))-route.targets(:,a(11,k)))<1e-6)
    assert(max(abs(b(:,k:ends(i)-1)-a(:,k+1:ends(i))),[],'all')<1e-6)
end
cuts=ends(L.Termination=="checkpoint_cutoff");
assert(numel(cuts)==10 && ~any(success(cuts)|timeout(cuts)|bad(cuts)))
for k=cuts'
    x(k).IsDone=false;
end
L.EndIndex=ends;
L.IsTerminal=~ismember(ends,cuts);
writetable(L,root+"/boundaries.csv")
p=timeAwareV1(a,1.6); q=timeAwareV1(b,1.6);
for k=1:numel(x)
    x(k).Observation={p(:,k)};
    x(k).NextObservation={q(:,k)};
end
opt=agent.AgentOptions;
opt.ActorOptimizerOptions.LearnRate=1e-4;
for j=1:numel(opt.CriticOptimizerOptions)
    opt.CriticOptimizerOptions(j).LearnRate=3e-4;
end
agent.AgentOptions=opt;
agent.ExperienceBuffer=rlReplayMemory(rlNumericSpec([20 1]),rlNumericSpec([7 1],LowerLimit=-ones(7,1),UpperLimit=ones(7,1)),80000);
append(agent.ExperienceBuffer,x)
metadata.gain=1.6; metadata.transform="timeAwareV1"; metadata.resetSeed=41033;
save(root+"/prepared.mat","agent","metadata","-v7.3")
tmp=load(root+"/prepared.mat");
s=saveobj(tmp.agent);
assert(isequaln(allExperiences(tmp.agent.ExperienceBuffer),x))
assert(isequaln(orig.PolicyState,s.PolicyState))
for field=["ActorOptimizer","CriticOptimizer","EntropyOptimizer"]
    for j=1:numel(s.(field))
        old=struct(orig.(field)(j)); new=struct(s.(field)(j));
        fprintf("%s %d updates %d rate %.8g\n",field,j,new.NumUpdates,new.LearnRate)
        assert(isequaln(old.GradientMovingAverage,new.GradientMovingAverage) && isequaln(old.SquaredGradientMovingAverage,new.SquaredGradientMovingAverage) && new.NumUpdates==old.NumUpdates)
        if field~="EntropyOptimizer", assert(new.NumUpdates>0); end
    end
end
for field=["Actor","Critic","TargetCritic"]
    for j=1:numel(s.(field))
        l=getModel(orig.(field)(j)); r=getModel(s.(field)(j));
        assert(isequaln(l.Learnables.Value,r.Learnables.Value))
    end
end
assert(s.ActorOptimizer.LearnRate==1e-4 && all([s.CriticOptimizer.LearnRate]==3e-4))
disp("Verified 401 clock points, 50000 transitions, 10 nonterminal cuts and optimizer recovery")
writematrix([401,numel(x),numel(cuts),gap],root+"/migration-ok.csv")
end
