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
assert(strcmp(ui.status.Text,'[i] stopped') && strcmp(ui.stopButton.Enable,'off'));
assert(strcmp(ui.checkpointChoice.Value,'ckpt-0200360'));
assert(any(contains(string(ui.configText.Value),'joint-limit barrier 0.5 within 0.3 rad')));
selectTab(ui,'Train');
selectTab(ui,'Evaluate & Export');
assert(istable(ui.episodesTable.Data) && height(ui.episodesTable.Data)==1436);
selectTab(ui,'Evaluate & Export');
assert(height(ui.caseTable.Data)==10);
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
resume = findobj(app,'Text','Prepare checkpoint continuation'); assert(strcmp(resume.Enable,'on'));
resume.ButtonPushedFcn(resume,[]); % Draft only; deliberately do not press Start or preflight.
assert(any(contains(string(ui.configText.Value),'ckpt-0200360')));
assert(contains(string(ui.footer.Text),'Checkpoint settings loaded for the next run'));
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
