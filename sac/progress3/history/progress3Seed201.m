function progress3Seed201
% Run from the SAC review checkout with this folder on the MATLAB path.
root = string(fileparts(mfilename('fullpath')));
addpath(genpath('src'),'config','approach3','approach4')
checkpoint = "output/approach4-v1/step1500.mat";
expected = lower(strtrim(string(fileread("output/approach4-v1/frozen.sha256"))));
assert(checksum(checkpoint)==expected)
load(checkpoint,"agent","metadata")
cfg = metadata.configuration;
assert(cfg.tuningSeed==201 && cfg.curriculumWaypoints==4 && cfg.maxSteps==400)
assert(cfg.positionTolerance==.02 && cfg.holdSteps==10 && cfg.dt==.05 && all(cfg.maxIncrement==.01))
assert(metadata.gain==1.6 && metadata.transform=="timeAwareV1")
agent.UseExplorationPolicy=false;
model=pandaModel(cfg);
cases=sampleCases(model,cfg,201,10,3);
archive=load("output/sac-precision-20261212-171110-015/tuning-cases.mat","tuning");
for j=1:10
    c=cases(j);
    old=archive.tuning(j);
    assert(c.id==compose("201-%03d",j) && c.id==old.id)
    assert(isequal(c.q0,old.q0) && isequal(c.targets,old.targets) && isequal(c.witness,old.witness))
end
fprintf("All 10 cases match archived IDs, starts, targets and witnesses.\n")
save(root+"/cases.mat","cases","cfg")
weights=weights4(agent);
before=allExperiences(agent.ExperienceBuffer);
assert(numel(before)==51500)
scores=score4(agent,model,cfg,cases,root+"/traces");
assert(isequaln(weights,weights4(agent)))
assert(isequaln(before,allExperiences(agent.ExperienceBuffer)))
assert(checksum(checkpoint)==expected)
report=struct("checkpoint",checkpoint,"sha256",expected,"matlab",version,"seed",201, ...
    "gain",1.6,"clock","actual","archiveMatches",10,"replayEntries",numel(before), ...
    "weightsVerified",true,"replayVerified",true,"checkpointVerified",true, ...
    "evaluationSteps",sum(scores.Steps),"trainingSteps",0,"remaining",4500);
fid=fopen(root+"/verification.json","w");
fprintf(fid,"%s",jsonencode(report,PrettyPrint=true));
fclose(fid);
disp(report)
end

function h=checksum(file)
fid=fopen(file,'r');
data=fread(fid,Inf,'*int8');
fclose(fid);
md=java.security.MessageDigest.getInstance('SHA-256');
md.update(data);
h=lower(string(reshape(dec2hex(typecast(md.digest(),'uint8'),2).',1,[])));
end
