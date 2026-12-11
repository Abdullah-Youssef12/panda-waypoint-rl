function entry = td3SaveCheckpoint(agent,runDir,checkpoint)
% Save, reload-verify and promote one checkpoint, then update the manifest atomically.
% checkpoint: kind, stage, stageSteps, stageUsed, globalSteps, episode, learn counters,
% rngState, runId, spec, stageBudget.
id = sprintf("ckpt-%07d",checkpoint.globalSteps);
root = fullfile(runDir,"checkpoints");
final = fullfile(root,id);
partial = final+".partial";
if isfolder(final)
    % Same boundary already saved (for example a stage end right after a periodic save).
    entry = readEntry(final);
    return
end
if isfolder(partial), rmdir(partial,"s"); end
mkdir(partial)
checkpoint.id = id;
checkpoint.savedAt = string(datetime("now",Format="yyyy-MM-dd'T'HH:mm:ss"));
checkpoint.sharedSource = sharedSourceFingerprint;
checkpoint.specHash = td3Hash(jsonencode(checkpoint.spec));
file = fullfile(partial,"agent.mat");
save(file,"agent","checkpoint")

%% Reload and compare the learned weights before promoting
saved = load(file,"agent","checkpoint");
same = isequal(getLearnableParameters(getActor(saved.agent)),getLearnableParameters(getActor(agent)));
critics = getCritic(agent); reloaded = getCritic(saved.agent);
for k = 1:numel(critics)
    same = same && isequal(getLearnableParameters(reloaded(k)),getLearnableParameters(critics(k)));
end
assert(same,"td3:checkpoint","Checkpoint %s did not reload identical weights",id)
info = dir(file);
entry = struct("id",id,"kind",checkpoint.kind,"stage",checkpoint.stage, ...
    "stageSteps",checkpoint.stageSteps,"globalSteps",checkpoint.globalSteps, ...
    "episode",checkpoint.episode,"learnCallsTotal",checkpoint.learnCallsTotal, ...
    "savedAt",checkpoint.savedAt,"file","checkpoints/"+id+"/agent.mat","bytes",info.bytes, ...
    "verified",true,"contents",struct("experienceBuffer",agent.AgentOptions.InfoToSave.ExperienceBuffer, ...
    "optimizer",agent.AgentOptions.InfoToSave.Optimizer,"targets",agent.AgentOptions.InfoToSave.Target, ...
    "rngState",true),"sharedSource",checkpoint.sharedSource,"spec",checkpoint.specHash);
writeJson(fullfile(partial,"checkpoint.json"),entry)
movefile(partial,final)

%% Replace the manifest
manifestPath = fullfile(root,"manifest.json");
list = {};
if isfile(manifestPath)
    m = jsondecode(fileread(manifestPath));
    list = num2cell(m.checkpoints(:)).';
end
list{end+1} = entry;
m = struct("schema","td3-checkpoints/1","runId",checkpoint.runId,"latest",id,"checkpoints",{list});
writeJson(manifestPath,m)
end

function entry = readEntry(folder)
entry = jsondecode(fileread(fullfile(folder,"checkpoint.json")));
end

function writeJson(path,value)
tmp = path+".tmp";
fid = fopen(tmp,"w","n","UTF-8");
assert(fid>=0,"td3:io","Cannot write %s",tmp)
fwrite(fid,char(string(jsonencode(value,PrettyPrint=true))+newline),"char");
fclose(fid);
movefile(tmp,path,"f");
end
