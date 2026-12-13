function td3_run5_selfcheck(root)
% Saved-data app regression only. Never invokes Start, Stop, training or evaluation.
arguments
    root (1,1) string = string(fileparts(fileparts(fileparts(fileparts(mfilename('fullpath'))))))
end
addpath(fullfile(root,'scripts','td3','gui'));
files = [dir(fullfile(root,'scripts','td3','gui','*.m')); dir(fullfile(root,'scripts','td3','td3_replay.m'))];
for k = 1:numel(files)
    issues = checkcode(fullfile(files(k).folder,files(k).name),'-id');
    assert(isempty(issues),'Static diagnostics in %s',files(k).name);
end
disp('RUN5_CHECKCODE_PASS (0 messages)');
td3_gui_selfcheck(root,true);
td3_style_selfcheck(root,false);
id = 'td3-dev-20261212-172907-282'; evalId = 'td3-eval-20261213-000840-789';
data = td3DataAdapter("detail",root,id);
assert(data.state=="stopped" && height(data.episodes)==1436 && ~isempty(data.learning));
assert(data.episodes.GlobalStep(end)==200360 && isequal(unique(data.episodes.StartWaypoint),[1;3;4]));
assert(contains(data.reason,'Stopped in stage 3 at global step 200360'));
assert(data.checkpoints(end)=="ckpt-0200360" && contains(data.variantText,'joint-limit barrier 0.5 within 0.3 rad'));
assert(~isfile(fullfile(root,'output',id,'policy.mat')));
row = find(data.evaluations.Evaluation==string(evalId),1); assert(~isempty(row));
assert(data.evaluations.Successes(row)=="10" && data.evaluations.Cases(row)=="10");
assert(contains(data.evaluations.TD3Code(row),'changed since training'));
benchmark = td3DataAdapter("benchmark",root,id);
assert(any(contains(benchmark,'ckpt-0200360')) && any(contains(benchmark,'10/10 successes')));
assert(any(contains(benchmark,'changed since training')));
evalFolder = fullfile(root,'output',evalId);
cases = readtable(fullfile(evalFolder,'episodes.csv'),TextType="string");
td3_replay_selfcheck(evalFolder,string(cases.CaseId(1)));
index = readtable(fullfile(root,'output',id,'traces','index.csv'),TextType="string");
short = find(ismember(index.Episode,data.episodes.Episode(data.episodes.StartWaypoint>1)),1);
assert(~isempty(short)); td3_replay_selfcheck(fullfile(root,'output',id),index.Episode(short));
beforeFigures = numel(findall(groot,'Type','figure')); beforeTimers = numel(timerfindall);
app = td3_workstation(root); cleanup = onCleanup(@() closeIfValid(app)); ui = app.UserData;
ui.runChoice.Value = id; ui.runChoice.ValueChangedFcn(ui.runChoice,[]);
assert(strcmp(ui.status.Text,'Stopped') && strcmp(ui.stopButton.Enable,'off'));
assert(strcmp(ui.checkpointChoice.Value,'ckpt-0200360'));
selectTab(ui,'Train');
assert(any(contains(string(ui.metrics.Data(:,2)),'joint-limit barrier 0.5 within 0.3 rad')));
selectTab(ui,'Evaluate & Export');
tests = ui.evaluationTable.Data; row = find(contains(tests.Test,'13 Dec 00:08'),1); assert(~isempty(row));
assert(isequal(tests.Properties.VariableNames,{'Test','Status','Checkpoint','Successes','Waypoints','Median final error (m)'}));
assert(tests.Successes(row)=="10 / 10");
ui.evaluationTable.CellSelectionCallback(ui.evaluationTable,struct('Indices',[row 1]));
assert(strcmp(ui.openCasesButton.Enable,'on') && endsWith(ui.casesFile(),fullfile(evalId,'episodes.csv')));
assert(height(readtable(ui.casesFile(),TextType="string"))==height(cases));
selectTab(ui,'Train');
% Verify the actual plotted points, not just the adapter's episode table.
axesList = findall(app,'Type','axes'); foundCurve = false;
for ax = axesList'
    if isequal(string(ax.XLabel.String),"Environment steps")
        curves = findobj(ax,'Type','line'); assert(~isempty(curves));
        assert(isequal(curves(1).XData(:),data.episodes.GlobalStep));
        assert(isequal(curves(1).YData(:),data.episodes.Return)); foundCurve = true;
    end
end
assert(foundCurve);
selectTab(ui,'Observe');
for k = 1:height(cases)
    choice = find(contains(string(ui.replayChoice.Items),'Test · 13 Dec 00:08') & ...
        endsWith(string(ui.replayChoice.Items),string(cases.CaseId(k))),1);
    assert(~isempty(choice)); ui.replayChoice.Value = choice;
    ui.replayButton.ButtonPushedFcn(ui.replayButton,[]);
    assert(strcmp(ui.scrub.Enable,'on'),'%s',ui.footer.Text);
    ui.scrub.Value = ui.scrub.Limits(2); ui.scrub.ValueChangedFcn(ui.scrub,[]);
    frame = ui.replayStatus; assert(~isempty(frame));
    labels = findall(app,'Type','text');
    assert(any(arrayfun(@(label) contains(string(label.String),'W4 done'),labels)));
    fprintf('RUN5_CASE_REPLAY_PASS %s\n',cases.CaseId(k));
end
% Play actually plays: the loaded trace advances on its own, then Pause stops it.
ui.playButton.ButtonPushedFcn(ui.playButton,[]); pause(1.2);
assert(strcmp(ui.playback.Running,'on') && ui.scrub.Value>0,'Play must advance the loaded trace.');
ui.playButton.ButtonPushedFcn(ui.playButton,[]); assert(strcmp(ui.playback.Running,'off'));
assert(isempty(findobj(app,'Text','Prepare checkpoint continuation')) && isempty(findobj(app,'Text','Check settings')));
clear cleanup;
assert(numel(findall(groot,'Type','figure'))==beforeFigures && numel(timerfindall)==beforeTimers);
fprintf('RUN5_APPCHECK_PASS figures=%d timers=%d (saved data only)\n',beforeFigures,beforeTimers);
end

function closeIfValid(f)
if isvalid(f), close(f); end
end

function selectTab(ui,title)
ui.tabs.SelectedTab = findobj(ui.tabs,'Title',title);
ui.tabs.SelectionChangedFcn(ui.tabs,[]);
end
