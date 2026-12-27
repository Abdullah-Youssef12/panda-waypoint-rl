function [cfg,method] = appRunConfig(folder)
% The configuration a saved run was trained with. A run that is still working has none yet.
cfg = projectConfig;
[~,id] = fileparts(string(folder));
method = extractBefore(id,"-");
if isfile(fullfile(folder,"run.mat"))
    cfg = load(fullfile(folder,"run.mat"),"metadata").metadata.configuration;
    % Runs made before the clock limit showed the true remaining time.
    if ~isfield(cfg,"clockFloor"), cfg.clockFloor = 0; end
else
    job = appJobs(string(fileparts(folder)),id);
    if ~isempty(job), cfg = appConfig(job(1).draft); end
end
end
