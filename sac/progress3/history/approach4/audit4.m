function audit4
% Re-execute recorded SAC commands as an offline check, without learning.
root="output/approach4-v1";
choice=readtable(root+"/selected.csv");
s=load(root+"/step"+choice.Steps+".mat","agent","metadata");
cfg=s.metadata.configuration;
model=pandaModel(cfg);
load("output/sac-campaign-20261212-010243-973/stage-3-cases.mat","bank");
data=allExperiences(s.agent.ExperienceBuffer);
log=readtable(root+"/training.csv",TextType="string");
assert(numel(data)==50000+height(log))
rows=zeros(height(log),5);
for j=1:height(log)
    if log.Elapsed(j)==1
        c=bank(string({bank.id})==log.CaseId(j));
        [obs,st]=taskReset(model,c,cfg);
    end
    t=data(50000+j);
    x=timeAwareV1(obs,1.6);
    [obs,r,done,st]=taskStep(cfg.maxIncrement.*t.Action{1},st,model,cfg);
    y=timeAwareV1(obs,1.6);
    rows(j,:)=[j,max(abs(x-t.Observation{1})),max(abs(y-t.NextObservation{1})),abs(r-t.Reward),double(t.IsDone)];
    assert(done==t.IsDone && done==log.Done(j) && st.completed==log.Completed(j))
    assert(abs(st.error-log.ErrorM(j))<1e-9 && abs(r-log.Reward(j))<1e-9)
end
assert(max(rows(:,2:4),[],"all")<1e-9)
writetable(array2table(rows,VariableNames=["Step","CurrentGap","NextGap","RewardGap","Terminal"]),root+"/audit.csv")
fprintf("Verified %d replayed fine-tuning steps, max gap %.10g\n",height(log),max(rows(:,2:4),[],"all"))
end
