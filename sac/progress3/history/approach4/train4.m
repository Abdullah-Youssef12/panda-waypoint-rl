function train4
[~,~,model,bank,gate,~,~,root]=setup4;
assert(isfile(root+"/migration-ok.csv"))
load(root+"/prepared.mat","agent","metadata")
assert(isfile(root+"/baseSeen/episodes.csv")); cfg=metadata.configuration;
assert(metadata.gain==1.6 && agent.ExperienceBuffer.Length==50000)
assert(~isfile(root+"/training.csv"),"Existing attempt. Reconcile ledger first.")
agent.UseExplorationPolicy=true;
old=weights4(agent);
stream=RandStream('mt19937ar','Seed',41033);
rng(metadata.randomState)
done=true; episode=0; bad=0; perfect=0;
summary=table;
fid=fopen(root+"/training.csv","w");
fprintf(fid,"Step,Episode,CaseId,Elapsed,Active,Completed,Reward,ErrorM,Dwell,Done,Reason\n");
fclose(fid);
for k=1:6000
    if done
        episode=episode+1;
        route=bank(randi(stream,numel(bank)));
        [raw,state]=taskReset(model,route,cfg);
        obs=timeAwareV1(raw,1.6);
    end
    active=state.active;
    action=getAction(agent,{obs});
    assert(all(abs(action{1})<=1.000001))
    [raw,reward,done,state]=taskStep(cfg.maxIncrement.*action{1}(:),state,model,cfg);
    fid=fopen(root+"/training.csv","a");
    fprintf(fid,"%d,%d,%s,%d,%d,%d,%.16g,%.16g,%d,%d,%s\n",k,episode,state.caseId,state.steps,active,state.completed,reward,state.error,state.dwell,done,state.reason);
    fclose(fid);
    next=timeAwareV1(raw,1.6);
    exp=struct("Observation",{{obs}},"Action",{action},"Reward",reward,"NextObservation",{{next}},"IsDone",done);
    agent=learn(agent,exp);
    obs=next;
    if mod(k,500)~=0, continue, end
    assert(agent.ExperienceBuffer.Length==50000+k)
    data=allExperiences(agent.ExperienceBuffer);
    assert(data(end).IsDone==done && isequal(data(end).NextObservation{1},obs))
    clear data
    current=weights4(agent);
    change=cellfun(@(a,b)norm(a-b),current,old);
    assert(all(isfinite(change)&change>0))
    old=current;
    metadata.randomState=rng;
    metadata.resetState=stream.State;
    metadata.steps4=k;
    metadata.resetCursor=episode;
    metadata.totalConfirmed=289000+k;
    metadata.charged=294000+k;
    prefix=root+"/step"+k;
    save(prefix+".mat","agent","metadata","state","done","-v7")
    t=score4(agent,model,cfg,gate,prefix);
    rng(metadata.randomState)
    n=sum(t.Success); third=sum(t.Waypoints>=3); violations=sum(t.Collision|t.JointLimit);
    ent=double(getEntropyWeight(agent));
    s=table(k,n,third,violations,sum(t.Waypoints),mean(t.FinalErrorM),mean(t.SquaredActionChangeRad2(logical(t.Success))),ent,change(1),change(2),change(3), ...
        VariableNames=["Steps","Full","Third","Violations","Holds","ErrorM","Smooth","Entropy","ActorDelta","Critic1Delta","Critic2Delta"]);
    summary=[summary;s];
    writetable(summary,root+"/checks.csv")
    bad=(bad+1)*(n<9 || third<10);
    perfect=(perfect+1)*(n==12 && violations==0);
    if violations>0 || bad>=2 || perfect>=2 || (k==2000 && ~any(summary.Full>=10 & summary.Violations==0))
        break
    end
end
safe=summary(summary.Violations==0,:);
if ~isempty(safe)
    ranked=sortrows(safe,[-2 -5 6 7 1]);
    writetable(ranked(1,:),root+"/selected.csv")
end
fprintf("Training finished at %d steps\n",k)
end
