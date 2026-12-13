function td3_app_redesign_selfcheck(root)
% Saved-data checks only. Run after applying the patch; no training/evaluation.
arguments
    root (1,1) string = string(fileparts(fileparts(fileparts(fileparts(mfilename('fullpath'))))))
end
snapshot = td3DataAdapter("snapshot",root);
ids = string({snapshot.runs.id}); labels = string({snapshot.runs.label});
run5 = 'td3-dev-20261212-172907-282';
assert(startsWith(labels(ids==run5),'Run 5 · 12 Dec 17:29 · joint-limit barrier'));
assert(numel(unique(labels))==numel(labels));
assert(all(~contains(labels,'td3-')),'Folder IDs belong in tooltips, not run labels.');
assert(isequal(td3CheckpointLabels(["ckpt-0010000","ckpt-0200360"]), ...
    ["#1 · 10k steps","#2 · 200.36k steps"]));
original = struct('approvalNote','Original note','configuration',struct('approved',false,'dt',0.05));
display = td3HumanText(original);
assert(isfield(original,'approvalNote') && ~original.configuration.approved);
assert(~isfield(display,'approvalNote') && ~isfield(display.configuration,'approved') && display.configuration.dt==0.05);
assert(strcmp(td3HumanText('td3_preflight / cfg.approved'),'td3_preflight / cfg.approved'));
file = fullfile(root,'output',run5,'run.json'); sourceBefore = fileread(file);
beforeFigures = numel(findall(groot,'Type','figure')); beforeTimers = numel(timerfindall);
app = td3_workstation(root,"off"); cleanup = onCleanup(@() closeIfValid(app)); ui = app.UserData;
assert(~isfield(ui,'timer') && strcmp(ui.playback.Running,'off'));
assert(numel(timerfindall)==beforeTimers+1);
assert(~ui.showTests.Value && ~any(startsWith(string(ui.runChoice.ItemsData),'td3-smoke-')));
assert(strcmp(ui.reloadButton.Text,'Reload saved runs'));
ui.showTests.Value = true; ui.showTests.ValueChangedFcn(ui.showTests,[]);
smoke = find(startsWith(string(ui.runChoice.ItemsData),'td3-smoke-'),1); assert(~isempty(smoke));
ui.runChoice.Value = ui.runChoice.ItemsData{smoke}; ui.runChoice.ValueChangedFcn(ui.runChoice,[]);
ui.showTests.Value = false; ui.showTests.ValueChangedFcn(ui.showTests,[]);
assert(isempty(ui.runChoice.Value));
ui.runChoice.Value = run5; ui.runChoice.ValueChangedFcn(ui.runChoice,[]);
assert(strcmp(ui.runChoice.Tooltip,run5));
assert(startsWith(string(ui.checkpointChoice.Items{end}),"#"+numel(ui.checkpointChoice.Items)));
assert(strcmp(ui.checkpointChoice.Value,'ckpt-0200360'));
selectTab(ui,'Train'); rows = ui.episodesTable.Data; assert(height(rows)==1436);
selectTab(ui,'Configure'); ui.episodesTable.Data = {'hidden tab sentinel'};
ui.reloadButton.ButtonPushedFcn(ui.reloadButton,[]);
assert(isequal(ui.episodesTable.Data,{'hidden tab sentinel'}));
pause(6); % Longer than the removed five-second poll: no timer rewrites hidden tabs.
assert(isequal(ui.episodesTable.Data,{'hidden tab sentinel'}) && strcmp(ui.playback.Running,'off'));
selectTab(ui,'Train'); assert(isequaln(rows,ui.episodesTable.Data));
selectTab(ui,'Observe'); ui.replayButton.ButtonPushedFcn(ui.replayButton,[]);
assert(strcmp(ui.scrub.Enable,'on'),'%s',ui.footer.Text);
ui.playButton.ButtonPushedFcn(ui.playButton,[]);
selectTab(ui,'Configure'); assert(strcmp(ui.playback.Running,'off'));
assert(strcmp(sourceBefore,fileread(file)),'UI must not rewrite the saved run.');
clear cleanup;
assert(numel(findall(groot,'Type','figure'))==beforeFigures && numel(timerfindall)==beforeTimers);
disp('TD3_APP_REDESIGN_SELFCHECK_PASS (saved data only)');
end

function selectTab(ui,title)
ui.tabs.SelectedTab = findobj(ui.tabs,'Title',title);
ui.tabs.SelectionChangedFcn(ui.tabs,[]);
end

function closeIfValid(f)
if isvalid(f), close(f); end
end
