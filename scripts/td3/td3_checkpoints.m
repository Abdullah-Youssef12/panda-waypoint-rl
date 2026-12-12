function ck = td3_checkpoints(runDir)
% Table of the run's valid checkpoints: listed in the manifest, promoted (not .partial) and present.
% An unreadable manifest is an error (td3:checkpoints); a malformed entry is skipped with a warning.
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
try
    entries = jsondecode(fileread(manifest)).checkpoints;
catch err
    error("td3:checkpoints","%s cannot be read: %s",manifest,err.message)
end
if ~iscell(entries), entries = num2cell(entries); end
for c = entries(:).'
    e = c{1};
    try
        file = fullfile(runDir,e.file);
        if ~isfile(file) || ~e.verified
            continue
        end
        ck(end+1,:) = {e.id,e.kind,e.stage,e.stageSteps,e.globalSteps,e.episode,e.learnCallsTotal, ...
            e.savedAt,e.bytes,logical(e.verified),string(file)}; %#ok<AGROW>
    catch err
        warning("td3:checkpoints","Skipped a malformed entry in %s: %s",manifest,err.message)
    end
end
end
