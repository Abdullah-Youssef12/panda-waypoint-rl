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
assert(strcmp(ui.applyPresetButton.Text,'Apply preset'));
assert(all(~contains(string(ui.presetChoice.Items),'p3-td3')));
beforeDraft = ui.settings.Data;
ui.presetChoice.Value = 'p3-td3-300k-v2-lr3e-4-actorl2-0'; ui.presetChoice.ValueChangedFcn(ui.presetChoice,[]);
assert(isequaln(ui.settings.Data,beforeDraft),'Selecting a preset must only preview it.');
assert(contains(string(ui.presetExplanation.Text),'0.0003'));
ui.presetChoice.Value = 'baseline-defaults'; ui.loadPreset();
helpBefore = ui.settingsHelp.Value; ui.showSettingCode();
assert(isequal(ui.settingsHelp.Value,helpBefore) && contains(ui.footer.Text,'td3RunSpec.m'),'Show in code must use the editor, not the help panel.');
assert(isscalar(findall(app,'Type','uitextarea')),'Only the setting help box may hold text; no code or JSON panes.');

ui.showTests.Value = true; ui.showTests.ValueChangedFcn(ui.showTests,[]);
smoke = find(startsWith(string(ui.runChoice.ItemsData),'td3-smoke-'),1); assert(~isempty(smoke));
ui.runChoice.Value = ui.runChoice.ItemsData{smoke}; ui.runChoice.ValueChangedFcn(ui.runChoice,[]);
ui.showTests.Value = false; ui.showTests.ValueChangedFcn(ui.showTests,[]);
assert(isempty(ui.runChoice.Value));
ui.runChoice.Value = run5; ui.runChoice.ValueChangedFcn(ui.runChoice,[]);
assert(strcmp(ui.runChoice.Tooltip,run5));
assert(startsWith(string(ui.checkpointChoice.Items{end}),"#"+numel(ui.checkpointChoice.Items)));
assert(strcmp(ui.checkpointChoice.Value,'ckpt-0200360'));
selectTab(ui,'Evaluate & Export'); rows = ui.evaluationTable.Data; assert(~isempty(rows));
selectTab(ui,'Configure'); ui.evaluationTable.Data = {'hidden tab sentinel'};
ui.reloadButton.ButtonPushedFcn(ui.reloadButton,[]);
assert(isequal(ui.evaluationTable.Data,{'hidden tab sentinel'}));
pause(6); % Longer than the removed five-second poll: no timer rewrites hidden tabs.
assert(isequal(ui.evaluationTable.Data,{'hidden tab sentinel'}) && strcmp(ui.playback.Running,'off'));
selectTab(ui,'Evaluate & Export'); assert(isequaln(rows,ui.evaluationTable.Data));
assert(isequal(string(ui.exportFormat.Items),["CSV","JSON","MAT"]) && strcmp(ui.exportButton.Enable,'on'));
selectTab(ui,'Train');
assert(numel(ui.graphControls)==7);
for button = ui.graphControls
    button.ButtonPushedFcn(button,[]);
    bullets = splitlines(string(ui.highlights.Text)); bullets = bullets(strlength(bullets)>0);
    assert(numel(bullets)<=3 && all(startsWith(bullets,"•")),'Graph highlights must be at most three bullets.');
    assert(~(button.Text=="Failures" && any(contains(bullets,"Best"))),'Failure highlights must not call a failure count best.');
end
ui.graphControls(1).ButtonPushedFcn(ui.graphControls(1),[]);
checkTrainData();
selectTab(ui,'Compare & Tune');
assert(numel(ui.testMetrics.ColumnName)==3 && isscalar(findall(app,'Type','uitabgroup')));
checkSavedEvidence();
assert(isempty(findobj(ui.tabs,'Title','Diagnose')) && numel(ui.tabs.Children)==5);
selectTab(ui,'Observe'); assert(strcmp(ui.replayButton.Text,'Load saved trace'));
ui.replayButton.ButtonPushedFcn(ui.replayButton,[]);
assert(strcmp(ui.scrub.Enable,'on') && strcmp(ui.playButton.Enable,'on'),'%s',ui.footer.Text);
assert(strcmp(ui.replayButton.Text,'Loaded') && strcmp(ui.replayButton.Enable,'off'));
assert(ui.orbitDegreesPerPixel==0.6 && ~isfield(ui,'frameText'));
assert(isempty(findobj(app,'Title','Recorded frame details')) && isempty(findobj(app,'Title','About checkpoints (choose in header)')));
record = jsondecode(fileread(file)); model = pandaModel(record.configuration);
visual = pandaVisualModel(model); assert(isequal(visual.BodyNames,model.tree.BodyNames));
% Official Franka meshes (.dae from assets/franka_description), not loadrobot's stock .stl.
meshOf = @(body) string(body.Visuals);
links = ["panda_link"+(1:7),"panda_hand","panda_leftfinger","panda_rightfinger"];
official = all(endsWith(meshOf(visual.Base),"link0.dae")) && ...
    all(arrayfun(@(name) all(endsWith(meshOf(getBody(visual,name)),".dae")),links));
assert(official,'td3:SelfCheck','The app robot must use the official Franka meshes.');
replaySource = fileread(which('td3GuiReplay'));
assert(contains(replaySource,'pandaVisualModel(model)') && ~contains(replaySource,'loadrobot'), ...
    'td3:SelfCheck','Replay must build its robot with pandaVisualModel.');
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

function checkTrainData()
e = table((1:4)',[100;200;300;400],[1;2;3;4],["success";"joint_limit";"success";"truncated"], ...
    [0;0;0;1],[4;0;2;1],[1;1;3;4],[100;100;100;100],[10;20;0;NaN], ...
    'VariableNames',{'Episode','GlobalStep','Return','Outcome','Truncated','Waypoints','StartWaypoint','Steps','WallSeconds'});
d = td3TrainData(struct('episodes',e,'learning',table(),'summary',{{'Status','fixture'}}));
assert(d.windowSize==4 && isequal(d.window.StartWaypoint,[1;3;4]));
assert(d.window.EligibleAttempts(3)==0 && isnan(d.window.SuccessRate(3)));
g = d.graphs(string({d.graphs.name})=="Success"); assert(abs(g.y(end)-200/3)<1e-10);
g = d.graphs(string({d.graphs.name})=="Speed"); assert(abs(g.y(end)-200/30)<1e-10);
assert(isempty(td3TrainData(struct('episodes',table(),'learning',table(),'summary',{{'Status','none'}})).graphs));
end

function checkSavedEvidence()
% All fixture writes are in a fresh temporary folder, never the project output.
root = string(tempname); runId = "td3-dev-20000101-000000-001";
run = fullfile(root,'output',runId); mkdir(fullfile(run,'traces')); mkdir(fullfile(run,'checkpoints','ckpt-0000100'));
record = struct('schema','td3-run/1','runId',runId,'spec',struct('budget',100),'units','rad,m,s');
writeJson(fullfile(run,'run.json'),record);
episodes = table([1;2],[NaN;1.23456789012345],["joint_limit";"success"], ...
    'VariableNames',{'Episode','Loss','Outcome'});
writetable(episodes,fullfile(run,'episodes.csv'));
writetable(table([0;1],[0.01;0.02],'VariableNames',{'Step','ErrorM'}),fullfile(run,'traces','episode-000001.csv'));
writeJson(fullfile(run,'checkpoints','ckpt-0000100','checkpoint.json'),struct('id','ckpt-0000100','globalSteps',100));
evalA = fullfile(root,'output','td3-eval-20000101-000000-001'); mkdir(evalA);
evalB = fullfile(root,'output','td3-eval-20000101-000000-002'); mkdir(evalB);
final = fullfile(root,'output','td3-eval-20000101-000000-003'); mkdir(final);
info = struct('schema','td3-eval/1','runId',runId,'checkpoint','ckpt-0000100', ...
    'seed',201,'cases',2,'policy','greedy (no exploration)','sharedSource','fixture', ...
    'identity',struct('runTd3Digest','run-a','currentTd3Digest','eval-1'));
rows = table(["201-001";"201-002"],[1;0],[4;2],["success";"timeout"],[0.001;0.2], ...
    'VariableNames',{'CaseId','Success','Waypoints','Termination','FinalErrorM'});
cases = struct('id',{'201-001','201-002'},'target',{[1 2 3],[4 5 6]}); cfg = struct('maxSteps',400);
for folder = [evalA,evalB]
    writeJson(fullfile(folder,'eval.json'),info); writetable(rows,fullfile(folder,'episodes.csv'));
    save(fullfile(folder,'cases.mat'),'cases','cfg');
end
finalInfo = info; finalInfo.seed = 301; writeJson(fullfile(final,'eval.json'),finalInfo);
comparison = td3CompareTests(evalA,evalB);
assert(comparison.matched && strcmp(comparison.rows{1,2},'50.0% (1/2)'));
assert(strcmp(comparison.rows{2,2},'6 / 8') && strcmp(comparison.rows{3,2},'timeout: 1'));
other = info; other.identity.runTd3Digest = 'run-b'; writeJson(fullfile(evalB,'eval.json'),other);
comparison = td3CompareTests(evalA,evalB);
assert(comparison.matched,'td3:SelfCheck','Different training identities with the same evaluator must still match: %s', ...
    strjoin(comparison.note,' | '));
other.identity.currentTd3Digest = 'eval-2'; writeJson(fullfile(evalB,'eval.json'),other);
comparison = td3CompareTests(evalA,evalB);
assert(~comparison.matched && any(contains(comparison.note,'runtime equivalence unverified')), ...
    'A changed evaluator identity alone must not match.');
other = rmfield(info,'identity'); writeJson(fullfile(evalB,'eval.json'),other);
comparison = td3CompareTests(evalA,evalB);
assert(~comparison.matched && any(contains(comparison.note,'evaluator code not recorded')), ...
    'A missing evaluator identity must not match.');
writeJson(fullfile(evalB,'eval.json'),info);
cases(1).target = [9 9 9]; save(fullfile(evalB,'cases.mat'),'cases','cfg');
comparison = td3CompareTests(evalA,evalB);
assert(~comparison.matched,'Same seed with changed geometry must not match.');
comparison = td3CompareTests(evalA,final);
assert(~comparison.matched,'Final seed is excluded.');
source = fileread(fullfile(run,'episodes.csv'));
for format = ["CSV","JSON","MAT"]
    destination = fullfile(root,"export-"+format);
    manifest = td3ExportEvidence(root,runId,destination,format);
    assert(strcmp(manifest.status,'complete') && numel(manifest.evaluations)==2);
    assert(all(strlength(string({manifest.files.sha256}))==64));
    assert(any(contains(string({manifest.files.source}),'checkpoint.json')) && ...
        any(contains(string({manifest.files.source}),'episode-000001.csv')));
    entry = manifest.files(string({manifest.files.source})==fullfile(runId,'episodes.csv'));
    assert(strcmp(source,fileread(fullfile(destination,entry.original))));
    switch format
        case "CSV", assert(strcmp(source,fileread(fullfile(destination,entry.converted))));
        case "JSON"
            converted = jsondecode(fileread(fullfile(destination,entry.converted)));
            column = converted.data(string({converted.data.name})=="Loss");
            assert(isequal(column.nonfiniteIndices,1) && strcmp(column.nonfiniteTokens,'NaN'));
        case "MAT"
            converted = load(fullfile(destination,entry.converted));
            assert(isequaln(converted.evidence.data,episodes));
    end
    expectError(@() td3ExportEvidence(root,runId,destination,format),'td3:ExportExists');
end
expectError(@() td3ExportEvidence(root,runId,fullfile(run,'export'),"CSV"),'td3:ExportDestination');
cancelled = fullfile(root,'cancelled');
expectError(@() td3ExportEvidence(root,runId,cancelled,"CSV",@(fraction,file) false),'td3:ExportCancelled');
partial = jsondecode(fileread(fullfile(cancelled,'manifest.json'))); assert(strcmp(partial.status,'partial'));
assert(strcmp(source,fileread(fullfile(run,'episodes.csv'))),'Exporter must leave source bytes unchanged.');
disp("Saved-evidence fixtures retained: "+root);
end

function writeJson(file,value)
writelines(string(jsonencode(value)),file);
end

function expectError(action,id)
caught = false;
try
    action();
catch err
    caught = strcmp(err.identifier,id);
end
assert(caught,'Expected %s',id);
end
