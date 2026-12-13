function [file,line,code] = td3SettingSource(root,id)
% Source navigation is read-only; no setting is changed by opening its code.
file = fullfile(root,'src','agents','makeTD3.m'); token = char(id);
if ismember(string(id),["name","mode","budget","checkpointEvery","traceEvery","monitor"])
    file = fullfile(root,'src','td3','td3RunSpec.m'); token = ['options.' char(id)];
elseif ismember(string(id),["seed","curriculum","hiddenUnits","taskRules","actionBound","evaluationSet","evaluateEvery"])
    file = fullfile(root,'config','projectConfig.m');
end
assert(isfile(file),'td3:SourceMissing','Source file is unavailable: %s',file);
lines = splitlines(string(fileread(file))); line = find(contains(lower(lines),lower(token)),1);
if isempty(line), line = 1; end
indices = max(1,line-2):min(numel(lines),line+6);
code = compose('%4d  %s',indices',lines(indices));
end
