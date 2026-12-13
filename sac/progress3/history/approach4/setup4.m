function [agent,metadata,model,bank,gate,seen,logs,root] = setup4
root="output/approach4-v1";
p="output/sac-campaign-20261212-010243-973/";
focus="output/sac-fourth-focus-20261212-092434-753/block-01/";
load(focus+"policy.mat","agent","metadata");
load(p+"stage-3-cases.mat","bank","gate");
model=pandaModel(metadata.configuration);
logs=table;
for n=[16:21 24:26 0]
    if n==0
        t=readtable(focus+"training-episodes.csv",TextType="string");
        t=t(:,["CaseId","Steps","Termination","InitialWaypoint"]);
    else
        t=readtable(p+n+"-candidate-4-stage3-transfer/training-episodes.csv",TextType="string");
        t=t(:,["CaseId","Steps","Termination"]);
        t.InitialWaypoint=ones(height(t),1);
    end
    logs=[logs;t];
end
ids=logs.CaseId(logs.InitialWaypoint==1 & logs.Termination~="checkpoint_cutoff");
seen=bank(ismember(string({bank.id}),ids));
assert(numel(ids)==120 && numel(seen)==56 && sum(logs.Steps)==50000)
end
