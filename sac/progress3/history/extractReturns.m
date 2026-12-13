function extractReturns
root=string(fileparts(mfilename('fullpath')));
base="Project/panda-waypoint-sac-review/output/";
camp=base+"sac-campaign-20261212-010243-973/";
paths=[camp+"13-candidate-4-stage1-reserve/policy.mat",camp+"15-candidate-4-stage2-transfer/policy.mat",base+"approach4-v1/step1500.mat"];
for stage=1:3
    data=load(paths(stage),"agent");
    x=allExperiences(data.agent.ExperienceBuffer);
    fprintf("Stage %d, %d stored transitions\n",stage,numel(x))
    rewards=[x.Reward]';
    done=double([x.IsDone]');
    writematrix([rewards done],root+"/replay"+stage+".csv")
    disp(data.agent.AgentOptions)
    clear data x
end
end
