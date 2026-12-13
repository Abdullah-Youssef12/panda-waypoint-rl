function validate4
[~,~,model,bank,gate,seen,~,root]=setup4;
choice=readtable(root+"/selected.csv");
assert(choice.Violations==0 && ~isfolder(root+"/finalDev"))
prefix=root+"/step"+choice.Steps;
load(prefix+".mat","agent","metadata")
cfg=metadata.configuration;
assert(metadata.gain==1.6 && metadata.transform=="timeAwareV1")
agent.UseExplorationPolicy=false;
w=weights4(agent);
n=agent.ExperienceBuffer.Length;
t=score4(agent,model,cfg,gate,root+"/finalDev");
prior=readtable(prefix+"/episodes.csv");
assert(isequal(t.Waypoints,prior.Waypoints) && max(abs(t.FinalErrorM-prior.FinalErrorM))<1e-8)
assert(sum(t.Success)==choice.Full && ~any(t.Collision|t.JointLimit))
score4(agent,model,cfg,seen,root+"/finalSeen");
priorKeys=[keys4(bank);keys4(gate)];
files=dir("output/**/*.mat");
for f=files'
    if isempty(regexp(f.name,'(cases|routes|independent|development|resets)\.mat$','once')),continue,end
    if contains(f.folder,'approach4') || contains(f.folder,'assessment'),continue,end
    content=load(fullfile(f.folder,f.name));
    fields=fieldnames(content);
    for j=1:numel(fields)
        v=content.(fields{j});
        if isstruct(v) && isfield(v,'q0') && isfield(v,'targets') && ~isempty(v) && numel(v(1).targets)==12
            priorKeys=[priorKeys;keys4(v)];
        end
    end
end
assert(size(priorKeys,1)>=276)
seeds=[42033 43033 44033 45033];
fresh=cell(4,1); keys=[];
for j=1:4
    fresh{j}=sampleCases(model,cfg,seeds(j),50,3);
    keys=[keys;keys4(fresh{j})];
end
assert(size(unique(keys,"rows"),1)==200 && ~any(ismember(keys,priorKeys,"rows")))
fprintf("200 unique validation routes checked against %d distinct historical routes\n",size(unique(priorKeys,"rows"),1))
save(root+"/validation-bank.mat","fresh","seeds","priorKeys","keys")
workers=0;
if license('test','Distrib_Computing_Toolbox')
    try
        parpool('Processes',4);
        workers=4;
    catch err
        disp(err.message)
    end
end
parfor (j=1:4,workers)
    evaluateSeed(prefix,fresh{j},root+"/val"+seeds(j),w,n)
end
assert(isequaln(w,weights4(agent)) && n==agent.ExperienceBuffer.Length)
disp("Frozen validation complete")
end
function evaluateSeed(prefix,cases,path,w,n)
bundle=load(prefix+".mat","agent","metadata");
a=bundle.agent;
a.UseExplorationPolicy=false;
cfg=bundle.metadata.configuration;
assert(isequaln(w,weights4(a)) && n==a.ExperienceBuffer.Length)
score4(a,pandaModel(cfg),cfg,cases,path);
assert(isequaln(w,weights4(a)) && n==a.ExperienceBuffer.Length)
end
function k=keys4(cases)
k=zeros(numel(cases),19);
for i=1:numel(cases)
    k(i,:)=round([cases(i).q0(:);cases(i).targets(:)]',10);
end
end
