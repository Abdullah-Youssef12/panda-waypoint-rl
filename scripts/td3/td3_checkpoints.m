function ck = td3_checkpoints(runDir)
% Table of the run's valid checkpoints: listed in the manifest, promoted (not .partial) and present.
arguments
    runDir (1,1) string
end
names = ["Id","Kind","Stage","StageSteps","GlobalSteps","Episode","LearnCallsTotal","SavedAt","Bytes","Verified","File"];
types = ["string","string","double","double","double","double","double","string","double","logical","string"];
ck = table('Size',[0 numel(names)],'VariableTypes',types,'VariableNames',names);
manifest = fullfile(runDir,"checkpoints","manifest.json");
if ~isfile(manifest)
    return
end
m = jsondecode(fileread(manifest));
entries = m.checkpoints;
if iscell(entries), entries = [entries{:}]; end
for e = entries(:).'
    file = fullfile(runDir,e.file);
    if ~isfile(file) || ~e.verified
        continue
    end
    ck(end+1,:) = {e.id,e.kind,e.stage,e.stageSteps,e.globalSteps,e.episode,e.learnCallsTotal, ...
        e.savedAt,e.bytes,logical(e.verified),string(file)}; %#ok<AGROW>
end
end
