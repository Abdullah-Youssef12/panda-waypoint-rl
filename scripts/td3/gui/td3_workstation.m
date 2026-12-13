function fig = td3_workstation(root,visible)
% One-window TD3 operator workstation. Training is never run on the UI thread.
arguments
    root (1,1) string = string(fileparts(fileparts(fileparts(fileparts(mfilename('fullpath'))))))
    visible (1,1) string {mustBeMember(visible,["on","off"])} = "on"
end
cards = td3HumanText(jsondecode(fileread(fullfile(root,'docs','td3','cards.json'))));
draft = td3DataAdapter("preset",root,"baseline-defaults");
snapshot = td3DataAdapter("snapshot",root);
detail = td3DataAdapter("detail",root,"");
settingRows = []; diagnosticRows = []; polling = false;
replay = []; replayIndex = 0; replayKey = ""; playback = [];
fig = uifigure('Name','MCT464 | TD3 workstation','Position',[40 24 1780 1040],'Theme','light','Color',[0.98 0.98 0.99], ...
    'Visible',visible,'CloseRequestFcn',@closeApp);
main = uigridlayout(fig,[4 1]);
main.RowHeight = {38,52,'1x',38}; main.Padding = 8; main.RowSpacing = 8;
header = uigridlayout(main,[1 9]);
header.ColumnWidth = {36,'1x',114,84,200,142,92,114,60}; header.Padding = [0 0 0 0];
uilabel(header,'Text','Run','FontWeight','bold');
runChoice = uidropdown(header,'Items',{'No run yet'},'ItemsData',{''}, ...
    'ValueChangedFcn',@refresh);
showTests = uicheckbox(header,'Text','Show test runs','Value',false,'ValueChangedFcn',@refresh);
showTests.Tooltip = 'Smoke: fixed 600-step checks. Dev: development training.';
uilabel(header,'Text','Checkpoint','FontWeight','bold','HorizontalAlignment','right');
checkpointChoice = uidropdown(header,'Items',{'No checkpoint yet'},'ItemsData',{''},'Enable','off', ...
    'Tooltip','Used by Prepare checkpoint continuation (Train) and Evaluate. Empty evaluates policy.mat.', ...
    'ValueChangedFcn',@(s,e) set(s,'Tooltip',char("Saved checkpoint: "+string(s.Value))));
reloadButton = uibutton(header,'Text','Reload saved runs','ButtonPushedFcn',@refresh);
uilabel(header,'Text','Settings detail');
level = uidropdown(header,'Items',{'Basic','Advanced'},'ValueChangedFcn',@showSettings);
uilabel(header,'Text','TD3 only','FontWeight','bold');
statusGrid = uigridlayout(main,[2 1]); statusGrid.RowHeight = {26,'1x'}; statusGrid.Padding = 0; statusGrid.RowSpacing = 0;
status = uilabel(statusGrid,'Text','[i] No run yet','FontSize',15,'FontWeight','bold');
statusDetail = uilabel(statusGrid,'Text','Saved data | Reload saved runs to update','WordWrap','on','FontSize',10);
tabs = uitabgroup(main);
configure = uitab(tabs,'Title','Configure');
trainTab = uitab(tabs,'Title','Train');
observe = uitab(tabs,'Title','Observe');
diagnose = uitab(tabs,'Title','Diagnose');
compare = uitab(tabs,'Title','Compare & Tune');
evaluate = uitab(tabs,'Title','Evaluate & Export');
footer = uilabel(main,'Text','[i] Settings changes apply to the next run. Final seed 301 is reserved for assessment.', ...
    'WordWrap','on','FontSize',10);

% Configure: the selected row's full help is always readable beside its value.
cg = uigridlayout(configure,[6 2]);
cg.RowHeight = {38,40,'2x','1x',40,36}; cg.ColumnWidth = {'2x','1x'};
presets = uigridlayout(cg,[2 3]); presets.RowHeight = {30,28}; presets.Layout.Column = [1 2];
presets.ColumnWidth = {110,'1x',150}; presets.Padding = [0 0 0 0];
uilabel(presets,'Text','Preset');
presetIds = {'baseline-defaults','dev-tuned-v1','dev-tuned-v2-reward','p3-td3-300k-v2-lr3e-4-actorl2-0'};
presetNames = {'Baseline: short check','Development: first tuning','Development: reward tuning','Run 3: 300k steps, actor L2 off'};
presetDescriptions = ["Fixed 600-step smoke check using inspected baseline defaults."; ...
    "Saved first development tuning settings; load the recorded spec without guessing values."; ...
    "Saved reward-tuning settings; returns use a different scale from the shared baseline."; ...
    "Saved 300k-step development spec: learning rates 0.0003 and actor L2 regularization 0."];
presetChoice = uidropdown(presets,'Items',presetNames,'ItemsData',presetIds,'ValueChangedFcn',@previewPreset);
applyPresetButton = uibutton(presets,'Text','Apply preset','ButtonPushedFcn',@loadPreset);
presetExplanation = uilabel(presets,'Text',presetDescriptions(1),'WordWrap','on');
presetExplanation.Layout.Row = 2; presetExplanation.Layout.Column = [1 3]; selectedSetting = "name";
note = uilabel(cg,'Text','Select a preset to preview it; Apply preset changes next-run settings. Smoke is a fixed 600-step check; dev is development training.', ...
    'WordWrap','on'); note.Layout.Column = [1 2];
settingsTable = uitable(cg,'ColumnName',{'Setting','Next run (edit)','Saved run','Units: next / saved'}, ...
    'ColumnEditable',[false true false false],'RowName',{},'ColumnWidth',{175,150,'1x',160}, ...
    'CellSelectionCallback',@settingHelp,'CellEditCallback',@editSetting);
settingsHelp = uitextarea(cg,'Editable','off');
configText = uitextarea(cg,'Editable','off'); configText.Layout.Column = [1 2];
validateButton = uibutton(cg,'Text','Check settings','ButtonPushedFcn',@validateDraft);
validateButton.Tooltip = 'Checks input ranges and whether the run can start.';
startButton = uibutton(cg,'Text','Start training','Enable','off','ButtonPushedFcn',@startRun);
locked = uilabel(cg,'Text','Task and reward rules are read-only here. Final assessment is unavailable in this app.', ...
    'WordWrap','on'); locked.Layout.Column = [1 2];

tg = uigridlayout(trainTab,[4 2]); tg.RowHeight = {58,44,'2x','1x'};
trainMessage = uilabel(tg,'Text','No run yet','WordWrap','on'); trainMessage.Layout.Column = [1 2];
stopButton = uibutton(tg,'Text','Request safe stop','Enable','off','ButtonPushedFcn',@stopRun);
resumeButton = uibutton(tg,'Text','Prepare checkpoint continuation','Enable','off','ButtonPushedFcn',@resumeRun);
metrics = uitable(tg,'ColumnName',{'Recorded metric','Value / units'},'RowName',{});
graphPanel = uigridlayout(tg,[3 1]); graphPanel.RowHeight = {76,'1x',100};
graphButtons = uigridlayout(graphPanel,[2 4]); graphButtons.RowHeight = {32,32}; graphButtons.Padding = 0;
graphNames = {'Return','Success','Waypoints','Failures','Speed','Final error','Learning'};
graphControls = gobjects(1,numel(graphNames)); selectedGraph = "Return";
for gk = 1:numel(graphNames)
    graphControls(gk) = uibutton(graphButtons,'Text',graphNames{gk},'ButtonPushedFcn',@(button,event) selectGraph(string(button.Text)));
end
returnAxes = uiaxes(graphPanel); emptyAxes(returnAxes,'Training graph','No run yet');
graphNote = uilabel(graphPanel,'Text','No recorded episodes yet','WordWrap','on');
telemetry = uitabgroup(trainTab,'Visible','off');
curveTab = uitab(telemetry,'Title','Return');
learnerTab = uitab(telemetry,'Title','Learning');
eventsTab = uitab(telemetry,'Title','Events');
episodesTab = uitab(telemetry,'Title','Episodes');
returnTable = uitable(uigridlayout(curveTab,[1 1]),'RowName',{});
learningTable = uitable(uigridlayout(learnerTab,[1 1]),'RowName',{});
eventsTable = uitable(uigridlayout(eventsTab,[1 1]),'RowName',{});
episodesTable = uitable(uigridlayout(episodesTab,[1 1]),'RowName',{});
phasePanel = uigridlayout(tg,[2 2]); phasePanel.Layout.Column = [1 2];
phasePanel.RowHeight = {28,'1x'}; phasePanel.ColumnWidth = {210,'1x'};
uilabel(phasePanel,'Text','Your role at this phase','FontWeight','bold');
phaseChoice = uidropdown(phasePanel,'Items',cellstr(string({cards.phases.title})), ...
    'ValueChangedFcn',@showPhase);
phaseText = uitextarea(phasePanel,'Editable','off'); phaseText.Layout.Column = [1 2];

og = uigridlayout(observe,[5 2]); og.RowHeight = {30,34,'1x',40,150}; og.ColumnWidth = {'1x','1x'};
observationNote = uilabel(og,'Text','Training attempts include exploration noise. Frozen tests use the policy alone, without exploration or learning. Drag the 3D view to rotate (0.6 degrees/pixel).', ...
    'WordWrap','on'); observationNote.Layout.Column = [1 2];
replayChoice = uidropdown(og,'Items',{'No saved trace yet'},'ItemsData',0,'Enable','off');
replayButton = uibutton(og,'Text','Load saved trace','Enable','off','ButtonPushedFcn',@replayRun);
replayPanel = uipanel(og,'BorderType','none'); % Holds the 3D view: show() takes the axes out of grid sizing.
replayAxes = uiaxes(replayPanel,'Tag','td3-replay-axes','Units','normalized','OuterPosition',[0 0 1 1]); emptyAxes(replayAxes,'Saved Panda replay','No saved trace yet');
traceAxes = uiaxes(og); emptyAxes(traceAxes,'Recorded trace','No saved trace yet');
transport = uigridlayout(og,[1 6]); transport.Layout.Column = [1 2];
transport.ColumnWidth = {90,60,60,60,'1x',180}; transport.Padding = [0 0 0 0];
playButton = uibutton(transport,'Text','Play','Enable','off','ButtonPushedFcn',@togglePlay);
resetButton = uibutton(transport,'Text','Reset','Enable','off','ButtonPushedFcn',@(s,e) seek(0));
backButton = uibutton(transport,'Text','Back','Enable','off','ButtonPushedFcn',@(s,e) stepBy(-1));
stepButton = uibutton(transport,'Text','Step','Enable','off','ButtonPushedFcn',@(s,e) stepBy(1));
scrub = uislider(transport,'Limits',[0 1],'Enable','off','ValueChangedFcn',@(s,e) seek(round(s.Value)));
traceMetric = uidropdown(transport,'Items',{'Error (m)','Dwell (intervals)','Applied increments (rad)','Requested increments (rad)'}, ...
    'Enable','off','ValueChangedFcn',@plotTrace);
orbitPoint = []; orbitDegreesPerPixel = 0.6;
cursor = gobjects(0); playClock = []; playFrom = 0;

dg = uigridlayout(diagnose,[4 2]); dg.RowHeight = {48,34,'1x',170}; dg.ColumnWidth = {'1x','2x'};
diagnosticNote = uilabel(dg,'Text',string(cards.notice),'WordWrap','on'); diagnosticNote.Layout.Column = [1 2];
searchBox = uieditfield(dg,'text','Placeholder','What went wrong? Find a problem', ...
    'ValueChangingFcn',@(s,e) filterCards(string(e.Value)),'ValueChangedFcn',@(s,e) filterCards(string(s.Value)));
searchBox.Layout.Column = [1 2];
symptoms = uilistbox(dg,'ValueChangedFcn',@showDiagnostic);
diagnosticText = uitextarea(dg,'Editable','off');
diagnosticEvidence = uitextarea(dg,'Editable','off'); diagnosticEvidence.Layout.Column = [1 2];
diagnosticReplay = uidropdown(dg,'Items',{'No saved replay'},'ItemsData',0,'Enable','off');
diagnosticReplayButton = uibutton(dg,'Text','Open saved replay','Enable','off','ButtonPushedFcn',@openDiagnosticReplay);

pg = uigridlayout(compare,[5 2]); pg.RowHeight = {56,34,'1x',40,105};
compareNote = uilabel(pg,'Text','Choose two runs and their saved frozen tests. Compare success, targets, failures and final error; the match check uses saved cases, configuration and source identity.', ...
    'WordWrap','on'); compareNote.Layout.Column = [1 2];
compareA = uidropdown(pg,'Items',{'No run yet'},'ItemsData',{''},'ValueChangedFcn',@showComparison);
compareB = uidropdown(pg,'Items',{'No run yet'},'ItemsData',{''},'ValueChangedFcn',@showComparison);
comparisonText = uitextarea(pg,'Editable','off'); comparisonText.Layout.Column = [1 2];
cloneButton = uibutton(pg,'Text','Copy settings to next run','Enable','off','ButtonPushedFcn',@cloneDraft);
uilabel(pg,'Text','Copy Run A settings, then make one change in Configure before starting a new run.','WordWrap','on');
decisionText = uitextarea(pg,'Editable','off','Value', ...
    {'One-change review: record symptom, evidence, hypothesis, proposed change and expected metric.', ...
    'Use fresh matched seeds/budgets; label checkpoint reuse as warm-start unless exact continuation is verified.', ...
    'A persisted decision log awaits backend support.'}); decisionText.Layout.Column = [1 2];

eg = uigridlayout(evaluate,[6 2]); eg.RowHeight = {40,44,30,130,'1x',40};
evaluationNote = uilabel(eg,'Text','[i] Selected run vs run 3 ckpt-0160083: same frozen 10 seed-201 full-route cases, starts at W1; greedy, no learning or exploration. Final seed 301 stays locked.', ...
    'WordWrap','on'); evaluationNote.Layout.Column = [1 2];
evalButton = uibutton(eg,'Text','Evaluate development cases','Enable','off','ButtonPushedFcn',@evaluateRun);
exportButton = uibutton(eg,'Text','Export recorded evidence','Enable','off','ButtonPushedFcn',@exportRun);
uilabel(eg,'Text','Final assessment: locked','FontWeight','bold','BackgroundColor',[0.99 0.99 0.95]);
uilabel(eg,'Text','Final assessment is unavailable here.','WordWrap','on','BackgroundColor',[0.99 0.99 0.95]);
evaluationTable = uitable(eg,'ColumnName',{'Evidence','Availability'},'RowName',{}, ...
    'CellSelectionCallback',@(s,e) showCases(e.Indices)); evaluationTable.Layout.Column = [1 2];
caseTable = uitable(eg,'ColumnName',{'Cases'},'Data',{'Select an evaluation above to list its cases.'},'RowName',{});
caseTable.Layout.Column = [1 2];
benchmarkText = uitextarea(eg,'Editable','off'); benchmarkText.Layout.Row = 7; benchmarkText.Layout.Column = [1 2];
evaluationFooter = uilabel(eg,'Text','No evaluation yet. Exports must include real case IDs, source/config provenance, failures and units.', ...
    'WordWrap','on'); evaluationFooter.Layout.Column = [1 2];
evaluationFooter.Layout.Row = 6;
caseKey = "";

% Native panels and the existing controls share the Progress 2 / Doritos palette.
cg.RowHeight = {72,76,'1x',104,38,38,38}; cg.ColumnWidth = {'1.84x',620};
settingsTable.Parent = panelGrid(cg,'Next run settings',[0.96 0.98 1],3,1);
settingsHelp.Parent = panelGrid(cg,'Setting help',[1 1 1],3,2);
configText.Parent = panelGrid(cg,'Next run and saved settings',[0.96 0.97 0.98],4,[1 2]);
settingsTable.ColumnWidth = {210,220,'1x',120};
fileButtons = uigridlayout(cg,[1 3]); fileButtons.Layout.Row = 7; fileButtons.Layout.Column = [1 2];
fileButtons.ColumnWidth = {'1x','1x','1x'}; fileButtons.Padding = 0;
uibutton(fileButtons,'Text','Open this file in MATLAB','ButtonPushedFcn',@openSettingFile);
uibutton(fileButtons,'Text','Show in code','ButtonPushedFcn',@showSettingCode);
shortCheckButton = uibutton(fileButtons,'Text','Run a short check','ButtonPushedFcn',@shortCheck);
shortCheckButton.Tooltip = 'Prepares and checks the fixed 600-step smoke settings; a separate confirmation still precedes launch.';
configText.FontName = 'Consolas'; configText.FontSize = 11;

trainMessage.Layout.Row = 1;
graphPanel.Layout.Row = 2; graphPanel.Layout.Column = 1;
runPanel = panelGrid(tg,'Recorded run status',[0.96 0.98 1],2,2); runPanel.RowHeight = {76,'1x'};
actions = uigridlayout(runPanel,[2 1]); actions.RowHeight = {34,34}; actions.Padding = 0; actions.RowSpacing = 8;
stopButton.Parent = actions; stopButton.Layout.Row = 1; stopButton.Layout.Column = 1;
resumeButton.Parent = actions; resumeButton.Layout.Row = 2; resumeButton.Layout.Column = 1;
metrics.Parent = runPanel; metrics.Layout.Row = 2; metrics.Layout.Column = 1; metrics.ColumnWidth = {'1x','1x'};
phasePanel.Parent = panelGrid(tg,'Your role at this phase',[0.99 0.99 0.95],3,[1 2]);
phasePanel.Layout.Row = 1; phasePanel.Layout.Column = 1;
phaseHeading = findobj(phasePanel,'Type','uilabel'); delete(phaseHeading);
phasePanel.ColumnWidth = {'1x'}; phaseChoice.Layout.Column = 1; phaseText.Layout.Column = 1;
tg.RowHeight = {88,'1x',162}; tg.ColumnWidth = {'1.84x',620};

og.RowHeight = {64,34,'1x',48}; og.ColumnWidth = {'1.84x',620};
replayPanel.Title = 'Saved Panda replay'; replayPanel.BorderType = 'line'; replayPanel.BackgroundColor = [1 1 1];
recordPanel = panelGrid(og,'Recorded case',[0.96 0.99 1],3,2); recordPanel.RowHeight = {175,'1x'};
replayStatus = td3ReplayStatus(recordPanel);
traceAxes.Parent = recordPanel; traceAxes.Layout.Row = 2; traceAxes.Layout.Column = 1;
scrub.MinorTicks = [];
speedLabel = uilabel(transport,'Text','Speed');
speedChoice = uidropdown(transport,'Items',{'0.25x','0.5x','1x','2x','4x'}, ...
    'ItemsData',[0.25 0.5 1 2 4],'Value',1,'Enable','off','ValueChangedFcn',@speedChanged);
cameraChoice = uidropdown(transport,'Items',{'3D view','Top (XY)','Front (XZ)','Side (YZ)'}, ...
    'ItemsData',1:4,'Enable','off','ValueChangedFcn',@cameraChanged);

symptoms.Parent = panelGrid(dg,'What went wrong?',[1 1 1],3,1);
cardPanel = panelGrid(dg,'What to try next',[0.96 0.99 1],3,2); cardPanel.RowHeight = {28,'1x'};
diagnosticTitle = uilabel(cardPanel,'Text','Select a symptom','FontSize',15,'FontWeight','bold');
diagnosticText.Parent = cardPanel; diagnosticText.Layout.Row = 2; diagnosticText.Layout.Column = 1;
diagnosticEvidence.Parent = panelGrid(dg,'Recorded evidence',[0.96 0.98 1],4,[1 2]);
dg.RowHeight = {48,34,'1x',130,38}; diagnosticReplay.Layout.Row = 5; diagnosticReplayButton.Layout.Row = 5;

pg.RowHeight = {48,64,'1x',40,105};
compareA.Parent = panelGrid(pg,'Run A',[0.97 0.95 1],2,1);
compareB.Parent = panelGrid(pg,'Run B',[0.97 0.95 1],2,2);
comparisonTabs = uitabgroup(pg); comparisonTabs.Layout.Row = 3; comparisonTabs.Layout.Column = [1 2];
differenceTab = uitab(comparisonTabs,'Title','Differences & metrics');
differenceGrid = uigridlayout(differenceTab,[2 1]); differenceGrid.RowHeight = {'1x',120};
differenceTable = uitable(differenceGrid,'ColumnName',{'Setting','Run A','Run B'},'RowName',{},'ColumnWidth',{'1x','1x','1x'});
comparisonText.Parent = differenceGrid; comparisonText.Layout.Row = 2; comparisonText.Layout.Column = 1;
rawTab = uitab(comparisonTabs,'Title','Full recorded details');
comparisonDetails = uitextarea(uigridlayout(rawTab,[1 1]),'Editable','off','FontName','Consolas','FontSize',11);
decisionText.Parent = panelGrid(pg,'One-change review',[0.99 0.99 0.95],5,[1 2]);

eg.RowHeight = {56,38,34,120,180,44,110,260}; eg.Scrollable = 'on';
telemetry.Parent = eg; telemetry.Visible = 'on'; telemetry.Layout.Row = 8; telemetry.Layout.Column = [1 2];
evaluationTable.Parent = panelGrid(eg,'Development evaluations',[0.95 0.98 0.95],4,[1 2]);
caseTable.Parent = panelGrid(eg,'Recorded cases - select an evaluation above',[0.95 0.98 0.95],5,[1 2]);
for component = [settingsTable settingsHelp configText symptoms diagnosticEvidence compareA compareB decisionText evaluationTable caseTable]
    component.Layout.Row = 1; component.Layout.Column = 1; component.Parent.RowHeight = {'1x'}; component.Parent.ColumnWidth = {'1x'};
end
% Explicit saved test selection keeps the evaluated checkpoint visible.
pg.RowHeight = {56,110,'1x',40,105};
compareA.Parent.RowHeight = {32,32}; compareB.Parent.RowHeight = {32,32};
testA = uidropdown(compareA.Parent,'Items',{'No saved test'},'ItemsData',{''}, ...
    'Enable','off','ValueChangedFcn',@showComparison); testA.Layout.Row = 2;
testB = uidropdown(compareB.Parent,'Items',{'No saved test'},'ItemsData',{''}, ...
    'Enable','off','ValueChangedFcn',@showComparison); testB.Layout.Row = 2;
differenceGrid.RowHeight = {'1x',140};
testTab = uitab(comparisonTabs,'Title','Frozen test metrics');
testGrid = uigridlayout(testTab,[2 1]); testGrid.RowHeight = {160,'1x'};
testMetrics = uitable(testGrid,'ColumnName',{'Metric','Test A','Test B'}, ...
    'RowName',{},'ColumnWidth',{'1x','1x','1x'});
testMatch = uitextarea(testGrid,'Editable','off');
comparisonTabs.SelectedTab = testTab;
exportControls = uigridlayout(eg,[1 2]); exportControls.Layout.Row = 2; exportControls.Layout.Column = 2;
exportControls.ColumnWidth = {90,'1x'}; exportControls.Padding = 0;
exportFormat = uidropdown(exportControls,'Items',{'CSV','JSON','MAT'},'Tooltip','Export format; original source bytes are included in every format.');
exportButton.Parent = exportControls; exportButton.Layout.Row = 1; exportButton.Layout.Column = 2;

td3_style(fig,[40 24 1780 1040]);
fig.AutoResizeChildren = 'off'; fig.SizeChangedFcn = @resizeApp; resizeApp();

showSettings(); showPhase(); filterCards(""); refresh();
tabs.SelectionChangedFcn = @selectTab;
playback = timer('ExecutionMode','fixedSpacing','Period',0.05,'BusyMode','drop', ...
    'TimerFcn',@playTick,'ErrorFcn',@(s,e) pauseReplay());
fig.UserData = struct('root',root,'showTests',showTests,'reloadButton',reloadButton,'tabs',tabs,'settings',settingsTable, ...
    'diagnosticText',diagnosticText,'diagnosticEvidence',diagnosticEvidence,'diagnosticReplay',diagnosticReplay, ...
    'diagnosticReplayButton',diagnosticReplayButton,'search',searchBox,'symptoms',symptoms,'status',status,'runChoice',runChoice, ...
    'level',level,'startButton',startButton,'stopButton',stopButton, ...
    'presetExplanation',presetExplanation,'applyPresetButton',applyPresetButton,'showSettingCode',@showSettingCode, ...
    'presetChoice',presetChoice,'loadPreset',@loadPreset,'playback',playback,'replayChoice',replayChoice, ...
    'replayButton',replayButton,'scrub',scrub,'playButton',playButton,'validateButton',validateButton, ...
    'configText',configText,'footer',footer,'compareA',compareA,'compareB',compareB,'caseTable',caseTable, ...
    'evaluationTable',evaluationTable,'checkpointChoice',checkpointChoice, ...
    'testA',testA,'testB',testB,'testMetrics',testMetrics,'testMatch',testMatch, ...
    'exportFormat',exportFormat,'exportButton',exportButton, ...
    'speedChoice',speedChoice,'cameraChoice',cameraChoice,'replayStatus',replayStatus,'replayAxes',replayAxes,'traceAxes',traceAxes, ...
    'differenceTable',differenceTable,'comparisonDetails',comparisonDetails,'trainMessage',trainMessage, ...
    'orbitDegreesPerPixel',orbitDegreesPerPixel,'graphControls',graphControls,'trainAxes',returnAxes,'graphNote',graphNote,'rawTables',telemetry, ...
    'variantNote',note,'episodesTable',episodesTable,'benchmarkText',benchmarkText,'observationNote',observationNote);
% Saved data is reloaded only on user action; idle viewers own no polling timer.

    function refresh(varargin)
        if polling || ~isvalid(fig), return; end
        polling = true; finish = onCleanup(@() endPoll());
        try
            snapshot = td3DataAdapter("snapshot",root);
            updateRunList(runChoice); updateRunList(compareA); updateRunList(compareB);
            detail = td3DataAdapter("detail",root,string(runChoice.Value));
            noteText = "[i] "+detail.configSource+". Next-run settings are shown separately.";
            noteText = noteText+newline+"Run variant: "+detail.variantText+newline+ ...
                "Next run variant: "+td3DataAdapter("variant",root,draft);
            if ~isempty(fieldnames(draft.rewardOverrides))
                noteText = noteText+" [!] These TD3 reward settings use a different return scale.";
            end
            note.Text = displayText(noteText);
            status.Text = "[i] " + replace(string(detail.state),"_"," ");
            status.Tooltip = char(td3HumanText(string(snapshot.reason))); statusDetail.Text = "Reload saved runs to update. Smoke: 600-step checks; dev: development training.";
            if ~isempty(snapshot.locks), statusDetail.Text = displayText("[!] Run lock held: "+strjoin(snapshot.locks,", ")); end
            statusDetail.Tooltip = char(string(snapshot.reason)); runChoice.Tooltip = char(string(runChoice.Value));
            trainMessage.Text = displayText(string(detail.reason)); if ~startsWith(trainMessage.Text,"["), trainMessage.Text = "[i] "+trainMessage.Text; end
            trainMessage.Text = "[i] Variant: "+detail.variantText+newline+trainMessage.Text;
            setCapability(startButton,'start'); setCapability(stopButton,'stop');
            setCapability(resumeButton,'resume');
            setCapability(evalButton,'evaluate'); setCapability(exportButton,'export');
            if isempty(detail.checkpoints)
                checkpointChoice.Items = {'No checkpoint yet'}; checkpointChoice.ItemsData = {''};
                checkpointChoice.Enable = 'off';
            else
                old = string(checkpointChoice.Value); checkpointChoice.Items = cellstr(td3CheckpointLabels(detail.checkpoints));
                checkpointChoice.ItemsData = cellstr(detail.checkpoints); checkpointChoice.Enable = 'on';
                if ismember(old,detail.checkpoints), checkpointChoice.Value = char(old); else, checkpointChoice.Value = checkpointChoice.ItemsData{end}; end
            end
            checkpointChoice.Tooltip = char("Selected source: "+string(checkpointChoice.Value)+" | Used for Evaluate and checkpoint continuation.");
            resumeButton.Enable = onOff(snapshot.capabilities.resume && ~isempty(detail.checkpoints));
            resumeButton.Tooltip = 'Loads saved settings and checkpoint for the next run. Training counters may restart.';
            if isempty(detail.checkpoints), resumeButton.Tooltip = 'No saved checkpoint is available for this run.'; end
            cloneButton.Enable = onOff(~isempty(fieldnames(detail.spec)));
            cloneButton.Tooltip = 'Copies the complete saved spec, including overrides/reward/note, and clears resumeFrom.';
            if isempty(fieldnames(detail.spec)), cloneButton.Tooltip = 'Select a run with a readable complete saved spec.'; end
            updateReplayList();
            renderSelectedTab();
        catch err
            status.Text = "[!] Reload failed: " + td3HumanText(string(err.message));
            for button = [startButton stopButton resumeButton replayButton evalButton exportButton]
                button.Enable = 'off'; button.Tooltip = char(status.Text);
            end
        end
    end

    function selectTab(varargin)
        if tabs.SelectedTab~=observe, pauseReplay(); end
        renderSelectedTab();
    end

    function renderSelectedTab()
        % Plot and table work belongs to the visible tab, never an idle timer.
        if tabs.SelectedTab==configure
            showSettings(); configText.Value = configLines();
        elseif tabs.SelectedTab==trainTab
            data = td3TrainData(detail); metrics.Data = td3HumanText(data.summary);
            graphNote.Text = data.note; plotTraining(data);
        elseif tabs.SelectedTab==evaluate
            setTelemetry(returnTable,detail.episodes(:,intersect({'Episode','GlobalStep','Return'},detail.episodes.Properties.VariableNames,'stable')),'No recorded returns yet.');
            setTelemetry(learningTable,detail.learning,'No learner rows yet. NaN means no update, never zero loss.');
            setTelemetry(eventsTable,detail.events,'No recorded events yet.');
            setTelemetry(episodesTable,detail.episodes,'No recorded episodes yet.');
            episodesTable.Tooltip = 'Targets reached this attempt exclude skipped targets; StartWaypoint identifies short episodes.';
            benchmarkText.Value = displayText(td3DataAdapter("benchmark",root,string(runChoice.Value)));
            if isempty(detail.evaluations)
                evaluationTable.ColumnName = {'Evidence','Availability'};
                evaluationTable.Data = {'Development evaluation','No evaluation of this run yet'};
                caseTable.ColumnName = {'Cases'}; caseTable.Data = {'No evaluation selected.'}; caseKey = "";
                evaluationFooter.Text = 'No evaluation of this run yet. Choose a checkpoint in the header, then Evaluate development cases.';
            else
                rows = detail.evaluations; rows.Evaluation = displayText(rows.Evaluation);
                evaluationTable.Data = rows;
                evaluationTable.ColumnName = friendlyNames(detail.evaluations.Properties.VariableNames);
                if ~ismember(caseKey,detail.evaluationFolders), showCases([1 1]); end
                evaluationFooter.Text = sprintf(['%d evaluation(s) of this run, newest first. Click a row to list its cases; ' ...
                    'replay any case in Observe (Greedy frozen entries). Export saved evidence as CSV, JSON or MAT.'],numel(detail.evaluationFolders));
            end
        elseif tabs.SelectedTab==compare
            if isempty(compareA.Value), compareA.Value = runChoice.Value; end
            if isempty(compareB.Value) && ~isempty(compareA.Value)
                others = setdiff(string(compareB.ItemsData),["" string(compareA.Value)],'stable');
                baseline = "td3-dev-20261212-100303-651";
                if ismember(baseline,others), compareB.Value = char(baseline);
                elseif ~isempty(others), compareB.Value = char(others(1)); end
            end
            showComparison();
        elseif tabs.SelectedTab==diagnose && strcmp(symptoms.Enable,'on')
            showDiagnostic();
        end
    end

    function selectGraph(name)
        selectedGraph = name; plotTraining(td3TrainData(detail));
    end
    function plotTraining(data)
        for button = graphControls
            button.FontWeight = 'normal'; if string(button.Text)==selectedGraph, button.FontWeight = 'bold'; end
        end
        index = find(string({data.graphs.name})==selectedGraph,1);
        if isempty(index), emptyAxes(returnAxes,selectedGraph,'No recorded values for this graph'); return; end
        graph = data.graphs(index); legend(returnAxes,'off');
        plot(returnAxes,graph.x,graph.y,'LineWidth',1.3);
        returnAxes.XTickMode = 'auto'; returnAxes.YTickMode = 'auto';
        returnAxes.XLimMode = 'auto'; returnAxes.YLimMode = 'auto';
        grid(returnAxes,'on'); box(returnAxes,'on');
        xlabel(returnAxes,'Environment steps'); ylabel(returnAxes,graph.units); title(returnAxes,selectedGraph);
        if size(graph.y,2)>1, legend(returnAxes,cellstr(graph.labels),'Interpreter','none','Location','best'); end
    end
    function endPoll()
        polling = false;
    end

    function updateRunList(control)
        old = string(control.Value);
        rows = snapshot.runs;
        if ~showTests.Value, rows = rows(~strcmp({rows.mode},'smoke')); end
        ids = string({rows.id});
        control.Items = cellstr(["No run selected" string({rows.label})]); control.ItemsData = cellstr(["" ids]);
        control.Enable = 'on';
        if ismember(old,["" ids]), control.Value = char(old); else, control.Value = ''; end
        control.Tooltip = char(string(control.Value));
    end

    function setCapability(button,capability)
        available = snapshot.capabilities.(capability);
        if ~strcmp(capability,'start'), available = available && strlength(string(runChoice.Value)) > 0; end
        if strcmp(capability,'stop'), available = available && ismember(detail.state,["starting","running","stopping"]); end
        button.Enable = onOff(available);
        switch capability
            case 'start'
                button.Tooltip = 'Review the settings, then confirm Start. Training runs in a background MATLAB.';
                if ~available, button.Tooltip = 'Training support is unavailable.'; end
            case 'stop'
                button.Tooltip = 'Select a starting/running/stopping run. A stop request is not confirmation of a saved checkpoint.';
            case 'evaluate'
                button.Tooltip = 'Frozen greedy evaluation of the selected checkpoint (or policy.mat when none is selected) on the 10 seed-201 tuning cases, in a background MATLAB. Seed 301 stays locked.';
                if ~available, button.Tooltip = 'Select a run; td3_evaluate_launch / td3_list_evals must be available.'; end
            case 'export'
                button.Tooltip = 'Exports a read-only snapshot to a new folder outside output; original sources, units and hashes are included.';
            otherwise
                button.Tooltip = char(snapshot.reason);
        end
    end

    function showSettings(varargin)
        basic = ismember(string({cards.settings.id}),["name","mode","budget","checkpointEvery","monitor","explorationNoise"]);
        settingRows = find(basic | strcmp(level.Value,'Advanced'));
        data = cell(numel(settingRows),4);
        for row = 1:numel(settingRows)
            setting = cards.settings(settingRows(row));
            proposed = draftValue(string(setting.id)); actual = "Unavailable";
            if isfield(detail.config,setting.id), actual = valueText(detail.config.(setting.id)); end
            units = string(setting.units);
            if isNoiseSetting(string(setting.id))
                units = noiseUnits(draft)+" / "+noiseUnits(detail.config);
            end
            data(row,:) = {setting.label,char(proposed),char(actual),char(units)};
        end
        settingsTable.Data = data;
        settingHelp([],struct('Indices',[1 1]));
    end

    function settingHelp(~,event)
        if isempty(event.Indices), return; end
        setting = cards.settings(settingRows(event.Indices(1,1))); selectedSetting = string(setting.id);
        settingsHelp.Value = {setting.label; ['Units: ' setting.units]; ''; ...
            ['What it does: ' setting.meaning]; ''; ['Why it matters: ' setting.why]; ''; ...
            ['Valid range: ' setting.validRange]; ''; ['Source: ' setting.provenance]};
        if isNoiseSetting(string(setting.id))
            settingsHelp.Value{2} = char("Units: next run "+noiseUnits(draft)+" / saved "+noiseUnits(detail.config));
            settingsHelp.Value = [string(settingsHelp.Value); ""; "Next run noise units: "+noiseUnits(draft); ...
                "Saved noise units: "+noiseUnits(detail.config); ...
                "With action scaling, 1 agent unit = 0.01 rad. Full variant/noiseRad provenance is recorded below."];
        end
    end

    function editSetting(~,event)
        setting = cards.settings(settingRows(event.Indices(1)));
        if ~setting.editable
            footer.Text = "[!] " + string(setting.label) + " is read-only until inspected and supported by the backend.";
        else
            candidate = draft; value = string(event.NewData);
            if islogical(draft.(setting.id))
                if ~ismember(lower(value),["true","false"])
                    footer.Text = '[!] Monitor must be true or false.'; showSettings(); return;
                end
                candidate.(setting.id) = lower(value)=="true";
            elseif isnumeric(draft.(setting.id))
                candidate.(setting.id) = str2double(value);
            else
                candidate.(setting.id) = char(value);
            end
            problems = td3DataAdapter("validate",root,candidate);
            if isempty(problems)
                draft = candidate; footer.Text = "[i] Settings updated for the next run. Review them before Start.";
            else
                footer.Text = "[!] " + strjoin(problems," ");
            end
        end
        showSettings(); configText.Value = configLines();
    end

    function lines = configLines()
        lines = ["Next run variant: "+td3DataAdapter("variant",root,draft); "Run variant: "+detail.variantText; ...
            "Next run settings:"; string(jsonencode(td3HumanText(draft),PrettyPrint=true)); ...
            detail.configSource+":"; string(jsonencode(td3HumanText(detail.config),PrettyPrint=true))];
        lines = splitlines(displayText(strjoin(lines,newline)));
    end

    function previewPreset(varargin)
        index = find(strcmp(presetIds,presetChoice.Value),1);
        presetExplanation.Text = presetDescriptions(index); presetChoice.Tooltip = presetChoice.Value;
    end
    function openSettingFile(varargin)
        try
            [file,line] = td3SettingSource(root,selectedSetting);
            matlab.desktop.editor.openAndGoToLine(char(file),line);
        catch err
            footer.Text = "[!] "+string(err.message);
        end
    end
    function showSettingCode(varargin)
        try
            [file,line,code,sourceNote] = td3SettingSource(root,selectedSetting);
            configText.Value = ["Source: "+file+" (line "+line+")"; sourceNote(sourceNote~=""); code];
        catch err
            footer.Text = "[!] "+string(err.message);
        end
    end
    function shortCheck(varargin)
        draft = td3DataAdapter("preset",root,"baseline-defaults");
        presetChoice.Value = 'baseline-defaults'; previewPreset(); showSettings();
        validateDraft(); % startRun retains the backend validation and explicit launch confirmation.
        if isempty(td3ValidateDraft(draft)), startRun(); end
    end
    function loadPreset(varargin)
        try
            draft = td3DataAdapter("preset",root,string(presetChoice.Value)); previewPreset();
            showSettings(); configText.Value = configLines(); refresh();
            footer.Text = "[i] Preset applied to the next run. Review the settings before Start.";
        catch err
            footer.Text = "[!] "+td3HumanText(string(err.message));
        end
    end

    function value = draftValue(id)
        value = "Read-only";
        if isfield(draft,id), value = valueText(draft.(id)); return; end
        keys = {'actorLearnRate','ActorLearnRate';'criticLearnRate','CriticLearnRate'; ...
            'batchSize','MiniBatchSize';'bufferCapacity','ExperienceBufferLength'; ...
            'discountFactor','DiscountFactor';'learningFrequency','LearningFrequency'; ...
            'policyUpdateFrequency','PolicyUpdateFrequency';'targetUpdateFactor','TargetSmoothFactor'; ...
            'noiseDecay','ExplorationStdDecay';'explorationFloor','ExplorationStdMin'; ...
            'smoothingFloor','TargetSmoothStdMin';'smoothingLimit','TargetSmoothLimit'; ...
            'warmStartSteps','NumWarmStartSteps';'maxMiniBatchPerEpoch','MaxMiniBatchPerEpoch'; ...
            'targetUpdateFrequency','TargetUpdateFrequency'};
        if id=="rewardProgress" && isfield(draft.rewardOverrides,'progressPerMetre')
            value = valueText(draft.rewardOverrides.progressPerMetre); return;
        end
        if id=="rewardWaypoint" && isfield(draft.rewardOverrides,'waypoint')
            value = valueText(draft.rewardOverrides.waypoint); return;
        end
        if ~isfield(draft,'overrides'), return; end
        k = find(strcmp(keys(:,1),id),1);
        if ~isempty(k) && isfield(draft.overrides,keys{k,2}), value = valueText(draft.overrides.(keys{k,2})); end
        if id=="explorationNoise" || id=="smoothingNoise"
            names = string(fieldnames(draft.overrides)); prefix = "Exploration";
            if id=="smoothingNoise", prefix = "TargetSmooth"; end
            subset = struct();
            for key = names(startsWith(names,prefix)).', subset.(key) = draft.overrides.(key); end
            if ~isempty(fieldnames(subset)), value = valueText(subset); end
        end
    end

    function validateDraft(varargin)
        problems = td3DataAdapter("validate",root,draft);
        if ~isempty(problems), footer.Text = "[!] "+strjoin(problems," "); return; end
        try
            checks = td3DataAdapter("preflight",root,draft);
            configText.Value = [configLines(); "Run checks:"; td3HumanText(string(checks.Check)+" | "+string(checks.Status)+" | "+string(checks.Detail))];
            footer.Text = "[i] Settings checked. Review the results below.";
        catch err
            footer.Text = "[!] "+td3HumanText(string(err.message));
        end
    end

    function showPhase(varargin)
        index = find(strcmp({cards.phases.title},phaseChoice.Value),1);
        phaseText.Value = cards.phases(index).paragraphs;
    end

    function filterCards(query)
        diagnosticRows = [];
        for index = 1:numel(cards.diagnostics)
            if contains(lower(string(jsonencode(cards.diagnostics(index)))),lower(query))
                diagnosticRows(end+1) = index; %#ok<AGROW>
            end
        end
        if isempty(diagnosticRows)
            symptoms.Items = {'No matching symptom'}; symptoms.ItemsData = 0;
            symptoms.Enable = 'off'; diagnosticTitle.Text = 'No matching symptom'; diagnosticText.Value = {'No matching card. Try movement, dwell, reward, runtime or collision.'};
        else
            symptoms.Items = cellstr(string({cards.diagnostics(diagnosticRows).title}));
            symptoms.ItemsData = diagnosticRows; symptoms.Value = diagnosticRows(1); symptoms.Enable = 'on'; showDiagnostic();
        end
    end

    function showDiagnostic(varargin)
        if symptoms.Value == 0, return; end
        card = cards.diagnostics(symptoms.Value);
        diagnosticTitle.Text = card.title;
        diagnosticText.Value = {['Hypothesis: ' card.title]; ''; ['Inspect the recording: ' card.inspect]; ''; ...
            ['Try one change: ' card.decision]; ''; ['Metric to check: ' card.metrics]; ''; ...
            ['Keep the change only if: ' card.verify]; ''; ...
            'Suggestions only. Copy settings for the next run; starting remains explicit.'};
        evidence = ["Selected run: "+displayText(string(runChoice.Value)); string(detail.reason)];
        e = detail.episodes;
        if ~isempty(e)
            recent = e(max(1,height(e)-19):end,:); outcome = string(recent.Outcome);
            types = unique(outcome(~ismissing(outcome)),'stable');
            evidence(end+1) = "Last "+height(recent)+" training attempts (includes short episodes and truncations):";
            for kind = types.', evidence(end+1) = kind+": "+sum(outcome==kind); end %#ok<AGROW>
            if ismember('FinalErrorM',recent.Properties.VariableNames)
                evidence(end+1) = "Median final target error: "+numbers(median(recent.FinalErrorM,'omitnan'))+" m";
            end
        else
            evidence(end+1) = "No recorded training outcomes. This card is not a diagnosis of this run.";
        end
        diagnosticEvidence.Value = displayText(evidence);
        if isempty(detail.replays)
            diagnosticReplay.Items = {'No saved replay'}; diagnosticReplay.ItemsData = 0;
            diagnosticReplay.Enable = 'off'; diagnosticReplayButton.Enable = 'off';
        else
            old = diagnosticReplay.Value;
            diagnosticReplay.Items = cellstr(displayText(string({detail.replays.label})));
            diagnosticReplay.ItemsData = 1:numel(detail.replays);
            if ismember(old,diagnosticReplay.ItemsData), diagnosticReplay.Value = old; end
            diagnosticReplay.Enable = 'on'; diagnosticReplayButton.Enable = 'on';
        end
    end
    function openDiagnosticReplay(varargin)
        if diagnosticReplay.Value==0, return; end
        replayChoice.Value = diagnosticReplay.Value;
        tabs.SelectedTab = observe; renderSelectedTab(); replayRun();
    end

    function showCases(indices)
        if isempty(indices) || isempty(detail.evaluationFolders), return; end
        folder = detail.evaluationFolders(indices(1,1));
        rows = td3DataAdapter("evalcases",root,folder); caseKey = folder;
        [~,name] = fileparts(folder);
        if isempty(rows)
            caseTable.ColumnName = {'Cases'}; caseTable.Data = {char(displayText("No readable cases in "+name))};
        else
            names = rows.Properties.VariableNames; names{1} = 'Case ID';
            caseTable.Tooltip = char("Recorded evaluation: "+name);
            caseTable.ColumnName = friendlyNames(names);
            caseTable.Data = rows;
        end
    end
    function showComparison(varargin)
        compareA.Tooltip = char(string(compareA.Value)); compareB.Tooltip = char(string(compareB.Value));
        if isempty(compareA.Value) || isempty(compareB.Value)
            comparisonText.Value = {'Choose run A and run B above to compare their recorded configurations and metrics.'};
            differenceTable.Data = cell(0,3); comparisonDetails.Value = {'No pair selected.'};
            testMetrics.Data = cell(0,3); testMatch.Value = {'Choose two saved tests.'}; cloneButton.Enable = 'off'; return;
        end
        a = td3DataAdapter("detail",root,string(compareA.Value));
        b = td3DataAdapter("detail",root,string(compareB.Value));
        lines = ["A: "+string(compareA.Value); "B: "+string(compareB.Value)]; differenceRows = cell(0,3);
        updateTestChoice(testA,a); updateTestChoice(testB,b);
        result = td3CompareTests(string(testA.Value),string(testB.Value));
        testMetrics.Data = result.rows; testMatch.Value = displayText(result.note);
        testA.Tooltip = char(string(testA.Value)); testB.Tooltip = char(string(testB.Value));
        cloneButton.Enable = onOff(~isempty(fieldnames(a.spec)));
        lines = [lines; "Training budget A: "+savedBudget(a)+" | B: "+savedBudget(b); ...
            "Frozen test metrics use the explicitly selected tests above. Different training returns can use different reward scales."];
        if strcmp(compareA.Value,compareB.Value), lines(end+1) = "[i] Select two different runs for a comparison."; end
        [pa,ta] = leaves(td3HumanText(a.config),""); [pb,tb] = leaves(td3HumanText(b.config),""); differences = 0;
        for leaf = union(pa,pb,'stable').' % Leaf settings, so one changed option is one line.
            av = "<absent>"; bv = av;
            if any(pa==leaf), av = ta(find(pa==leaf,1)); end
            if any(pb==leaf), bv = tb(find(pb==leaf,1)); end
            if av ~= bv
                differenceRows(end+1,:) = {char(leaf),char(av),char(bv)}; differences = differences+1; %#ok<AGROW>
            end
        end
        if differences == 0, lines(end+1) = "No recorded configuration differences."; end
        differenceTable.Data = td3HumanText(differenceRows);
        comparisonDetails.Value = splitlines(displayText("Run A: "+string(compareA.Value)+newline+ ...
            string(jsonencode(td3HumanText(a.config),PrettyPrint=true))+newline+"Run B: "+string(compareB.Value)+newline+ ...
            string(jsonencode(td3HumanText(b.config),PrettyPrint=true))));
        lines(end+1) = "[!] Comparable case IDs, shared/source fingerprints and budgets must be verified before interpreting outcomes.";
        lines = [lines; ""; "Recorded A status / metrics:"; string(a.summary(:,1))+": "+string(a.summary(:,2)); ...
            ""; "Recorded B status / metrics:"; string(b.summary(:,1))+": "+string(b.summary(:,2))];
        comparisonText.Value = displayText(lines);
    end

    function updateTestChoice(control,saved)
        old = string(control.Value); folders = saved.evaluationFolders;
        folders = folders(arrayfun(@(f) isfile(fullfile(f,'eval.json')),folders)); % a running test has no eval.json yet
        if isempty(folders)
            control.Items = {'No saved test'}; control.ItemsData = {''}; control.Enable = 'off'; return;
        end
        labels = strings(size(folders));
        for j = 1:numel(folders)
            info = jsondecode(fileread(fullfile(folders(j),'eval.json')));
            [~,name] = fileparts(folders(j)); checkpoint = string(info.checkpoint);
            if checkpoint=="", checkpoint = "policy.mat"; end
            labels(j) = name+" | "+checkpoint+" | seed "+info.seed;
        end
        control.Items = cellstr(displayText(labels)); control.ItemsData = cellstr(folders); control.Enable = 'on';
        if ismember(old,folders), control.Value = char(old); else, control.Value = char(folders(1)); end
    end
    function text = savedBudget(saved)
        text = "Unavailable";
        if isfield(saved.spec,'budget'), text = string(saved.spec.budget)+" environment steps"; end
    end

    function cloneDraft(varargin)
        saved = td3DataAdapter("detail",root,string(compareA.Value));
        draft = saved.spec; draft.resumeFrom = '';
        name = char(draft.name); draft.name = [name(1:min(numel(name),40)) '-variant'];
        showSettings(); configText.Value = configLines(); tabs.SelectedTab = configure;
        footer.Text = "[i] Saved settings copied to the next run. Review them before Start.";
    end

    function startRun(varargin)
        if ~isempty(td3ValidateDraft(draft)), validateDraft(); return; end
        fresh = td3DataAdapter("snapshot",root);
        lines = ["Name: "+string(draft.name)+" | mode: "+string(draft.mode); ...
            "Budget: "+draft.budget+" environment steps | checkpoint every "+draft.checkpointEvery+" steps"; ...
            "Trace every "+draft.traceEvery+" episodes | monitor: "+valueText(draft.monitor); ...
            "TD3 option overrides: "+valueText(draft.overrides); ...
            "TD3 reward overrides: "+valueText(draft.rewardOverrides); ...
            "TD3 variant: "+td3DataAdapter("variant",root,draft); ...
            "Checkpoint source: "+string(draft.resumeFrom); ...
            "Start checks the settings, then launches a background MATLAB worker."];
        if ~isempty(fieldnames(draft.rewardOverrides))
            lines(end+1) = "[!] TD3 reward variant: returns differ from the shared SAC reward scale.";
        end
        if ~isempty(fresh.locks)
            lines = ["[!] Another run holds run.lock. Starting an additional worker can compete for resources:"; fresh.locks; ""; lines];
        end
        choice = uiconfirm(fig,displayText(strjoin(lines,newline)),'Review training settings', ...
            'Options',{'Start','Cancel'},'DefaultOption',2,'CancelOption',2);
        if strcmp(choice,'Start'), perform("start",draft); end
    end

    function stopRun(varargin)
        perform("stop",string(runChoice.Value));
    end
    function resumeRun(varargin)
        try
            draft = td3DataAdapter("continuation",root,string(runChoice.Value),string(checkpointChoice.Value));
            tabs.SelectedTab = configure; showSettings(); configText.Value = configLines();
            footer.Text = '[i] Checkpoint settings loaded for the next run. Training counters may restart. Review settings before Start.';
        catch err
            footer.Text = "[!] "+td3HumanText(string(err.message));
        end
    end
    function updateReplayList()
        old = replayChoice.Value;
        if isempty(detail.replays)
            replayChoice.Items = {'No saved trace yet'}; replayChoice.ItemsData = 0;
            replayChoice.Enable = 'off'; replayButton.Enable = 'off';
            replayButton.Tooltip = 'No saved training/evaluation trace is available.';
        else
            replayChoice.Items = cellstr(displayText(string({detail.replays.label}))); replayChoice.ItemsData = 1:numel(detail.replays);
            if isnumeric(old) && ismember(old,replayChoice.ItemsData), replayChoice.Value = old; end
            replayChoice.Enable = 'on'; replayButton.Enable = onOff(snapshot.capabilities.replay);
            replayButton.Tooltip = 'Reads a saved trace into these axes; never executes a rollout.';
        end
        if ~isempty(replay) && replayKey~=string(runChoice.Value)
            releaseReplay(); emptyAxes(replayAxes,'Saved Panda replay','Select and load a saved trace');
            emptyAxes(traceAxes,'Recorded trace','No saved trace loaded');
        end
    end
    function replayRun(varargin)
        try
            releaseReplay();
            item = detail.replays(replayChoice.Value);
            replayChoice.Tooltip = char(string(item.source));
            replay = td3DataAdapter("replay",root,item,replayAxes); title(replayAxes,"");
            replayKey = string(runChoice.Value); replayIndex = 0;
            scrub.Limits = [0 max(1,replay.n)]; scrub.MajorTicks = unique(round(linspace(0,replay.n,5))); playback.Period = replay.dt;
            for control = [playButton resetButton backButton stepButton], control.Enable = 'on'; end
            scrub.Enable = 'on'; traceMetric.Enable = 'on'; speedChoice.Enable = 'on'; cameraChoice.Enable = 'on'; cameraChoice.Value = 1;
            observationNote.Text = displayText("[i] "+replay.label+" | "+replay.caseId+". Training attempts include exploration noise; tests use the policy alone, without exploration or learning. Drag 3D: 0.6 degrees/pixel; playback speed is separate.");
            rotate3d(fig,'off'); replayAxes.Interactions = [];
            fig.WindowButtonDownFcn = @beginOrbit;
            fig.WindowButtonMotionFcn = @dragOrbit; fig.WindowButtonUpFcn = @endOrbit;
            seek(0); plotTrace();
        catch err
            releaseReplay(); footer.Text = "[!] "+td3HumanText(string(err.message));
        end
    end
    function seek(index)
        pauseReplay(); renderReplay(index);
    end
    function stepBy(delta)
        % A nested function reads the current replay; an anonymous callback would keep the empty one it was made with.
        if isempty(replay), return; end
        seek(min(replay.n,max(0,replayIndex+delta)));
    end
    function renderReplay(index)
        if isempty(replay), return; end
        replay.render(index); replayIndex = index; scrub.Value = index;
        frame = replay.frame(index); replayStatus.update(frame,index,replay.n,replay.holdSteps);
        if ~isempty(cursor) && isvalid(cursor), cursor.Value = index; end
    end
    function plotTrace(varargin)
        % Drawn once per trace or metric; playback only moves the cursor.
        if isempty(replay), return; end
        t = replay.trace; metric = string(traceMetric.Value);
        if metric=="Error (m)"
            values = t.ErrorM;
        elseif metric=="Dwell (intervals)"
            values = t.Dwell;
        elseif metric=="Applied increments (rad)"
            values = t{:,compose("Increment%d",1:7)};
        else
            values = t{:,compose("Requested%d",1:7)};
        end
        traceAxes.XTickMode = 'auto'; traceAxes.YTickMode = 'auto';
        traceAxes.XLimMode = 'auto'; traceAxes.YLimMode = 'auto';
        plot(traceAxes,t.Step,values,'LineWidth',1.3);
        if size(values,2)==1, traceAxes.Children(1).Color = [0.10 0.43 0.76]; end
        xlabel(traceAxes,'Episode step'); ylabel(traceAxes,metric);
        grid(traceAxes,'on'); box(traceAxes,'on'); traceAxes.FontSize = 11; traceAxes.Color = [1 1 1];
        title(traceAxes,'Recorded trace');
        if size(values,2)==7, legend(traceAxes,cellstr(compose("Joint %d",1:7)),'Location','best');
        else, legend(traceAxes,'off'); end
        cursor = xline(traceAxes,replayIndex,':','Playback','Color',[0.35 0.39 0.44]);
    end
    function togglePlay(varargin)
        if isempty(replay), return; end
        if strcmp(playback.Running,'on'), pauseReplay(); return; end
        if replayIndex>=replay.n, renderReplay(0); end
        playFrom = replayIndex; playClock = tic;
        playButton.Text = 'Pause'; start(playback);
    end
    function playTick(varargin)
        % Real-time pace: show the step due at this wall time, skipping frames the renderer cannot keep up with.
        if isempty(replay) || replayIndex>=replay.n || tabs.SelectedTab~=observe || strcmp(fig.Visible,'off')
            pauseReplay(); return;
        end
        try
            due = min(replay.n,playFrom+floor(toc(playClock)*speedChoice.Value/replay.dt));
            if due>replayIndex, renderReplay(due); end
        catch err
            pauseReplay(); footer.Text = "[!] Playback: "+td3HumanText(string(err.message));
        end
    end
    function pauseReplay()
        if ~isempty(playback) && isvalid(playback), stop(playback); end
        if isvalid(playButton), playButton.Text = 'Play'; end
    end
    function releaseReplay()
        pauseReplay(); orbitPoint = [];
        if ~isempty(replay), replay.close(); replay = []; end
        for control = [playButton resetButton backButton stepButton], control.Enable = 'off'; end
        scrub.Enable = 'off'; scrub.Value = 0; traceMetric.Enable = 'off';
        speedChoice.Enable = 'off'; cameraChoice.Enable = 'off'; replayStatus.reset();
    end
    function speedChanged(varargin)
        if ~isempty(playback) && strcmp(playback.Running,'on'), playFrom = replayIndex; playClock = tic; end
    end
    function beginOrbit(varargin)
        hit = fig.CurrentObject;
        if isempty(replay) || tabs.SelectedTab~=observe || cameraChoice.Value~=1 || ~strcmp(fig.SelectionType,'normal'), return; end
        if isequal(hit,replayAxes) || (~isempty(hit) && isequal(ancestor(hit,'axes'),replayAxes))
            orbitPoint = fig.CurrentPoint;
        end
    end
    function dragOrbit(varargin)
        if isempty(orbitPoint) || isempty(replay) || tabs.SelectedTab~=observe, return; end
        point = fig.CurrentPoint; delta = point-orbitPoint; orbitPoint = point;
        camorbit(replayAxes,-orbitDegreesPerPixel*delta(1),-orbitDegreesPerPixel*delta(2),'camera');
    end
    function endOrbit(varargin)
        orbitPoint = [];
    end
    function cameraChanged(varargin)
        if ~isempty(replay), replay.camera(cameraChoice.Value); end
    end
    function resizeApp(varargin)
        wide = fig.Position(3)>=1450;
        side = 420; unitsWidth = 190; if wide, side = 620; unitsWidth = 220; end
        settingsTable.ColumnWidth = {210,220,'1x',unitsWidth};
        for grid = [cg tg og], grid.ColumnWidth = {'1.84x',side}; end
        if wide
            transport.RowHeight = {46}; transport.ColumnWidth = {86,64,64,64,'1x',48,84,112,180};
            controls = {playButton,resetButton,backButton,stepButton,scrub,speedLabel,speedChoice,cameraChoice,traceMetric};
            for j = 1:numel(controls), controls{j}.Layout.Row = 1; controls{j}.Layout.Column = j; end
            og.RowHeight = {64,34,'1x',54};
        else
            transport.RowHeight = {46,34}; transport.ColumnWidth = {86,64,64,64,48,84,112,'1x',180};
            controls = {playButton,resetButton,backButton,stepButton};
            for j = 1:4, controls{j}.Layout.Row = 1; controls{j}.Layout.Column = j; end
            scrub.Layout.Row = 1; scrub.Layout.Column = [5 9];
            speedLabel.Layout.Row = 2; speedLabel.Layout.Column = 1;
            speedChoice.Layout.Row = 2; speedChoice.Layout.Column = [2 3];
            cameraChoice.Layout.Row = 2; cameraChoice.Layout.Column = [4 6];
            traceMetric.Layout.Row = 2; traceMetric.Layout.Column = [7 9];
            og.RowHeight = {64,34,'1x',88};
        end
    end
    function evaluateRun(varargin)
        source = string(checkpointChoice.Value); if source=="", source = "policy.mat"; end
        choice = uiconfirm(fig,displayText("Evaluate "+string(runChoice.Value)+" / "+source+ ...
            " on the 10 seed-201 tuning cases in a background MATLAB? No learning, no exploration; seed 301 is not used."), ...
            'Start development evaluation','Options',{'Evaluate','Cancel'},'DefaultOption',2,'CancelOption',2);
        if strcmp(choice,'Evaluate'), perform("evaluate",string(runChoice.Value),string(checkpointChoice.Value)); end
    end
    function exportRun(varargin)
        parent = uigetdir(char(root),'Choose a parent folder for a new evidence export');
        if isequal(parent,0), return; end
        destination = fullfile(string(parent),"td3-export-"+string(runChoice.Value)+"-"+ ...
            string(datetime('now','Format','yyyyMMdd-HHmmss-SSS')));
        progress = uiprogressdlg(fig,'Title','Export saved evidence','Message','Capturing saved files', ...
            'Cancelable','on','Value',0);
        finish = onCleanup(@() close(progress));
        try
            manifest = td3ExportEvidence(root,string(runChoice.Value),destination,string(exportFormat.Value), ...
                @(fraction,file) exportProgress(progress,fraction,file));
            footer.Text = "[i] Exported "+numel(manifest.files)+" evidence files to "+destination;
        catch err
            footer.Text = "[!] "+string(err.message)+" Destination: "+destination;
        end
    end
    function keepGoing = exportProgress(progress,fraction,file)
        progress.Value = fraction; progress.Message = char(file); drawnow;
        keepGoing = ~progress.CancelRequested;
    end
    function value = displayText(value)
        value = string(td3HumanText(value));
        for run = snapshot.runs
            value = replace(value,string(run.id),string(run.label));
        end
        ids = unique(string(regexp(char(strjoin(value(:),newline)), ...
            'td3-eval-\d{8}-\d{6}-\d{3}','match')));
        for id = ids
            stamp = extractAfter(id,'td3-eval-');
            date = string(datetime(extractBefore(stamp,16),'InputFormat','yyyyMMdd-HHmmss', ...
                'Format','d MMM HH:mm','Locale','en_GB'));
            value = replace(value,id,"Test · "+date);
        end
    end
    function perform(action,varargin)
        try
            message = td3DataAdapter(action,root,varargin{:});
            footer.Text = "[i] " + displayText(string(message)); refresh();
        catch err
            footer.Text = "[!] " + td3HumanText(string(err.message));
        end
    end
    function closeApp(varargin)
        releaseReplay();
        if ~isempty(playback) && isvalid(playback), delete(playback); end
        delete(fig); % Closing the viewer never claims to stop a training worker.
    end
end

function value = onOff(condition)
if condition, value = 'on'; else, value = 'off'; end
end

function emptyAxes(ax,heading,message)
cla(ax); view(ax,2); title(ax,heading); xlabel(ax,''); ylabel(ax,''); zlabel(ax,''); ax.XTick = []; ax.YTick = [];
xlim(ax,[0 1]); ylim(ax,[0 1]);
text(ax,0.5,0.5,message,'HorizontalAlignment','center','Units','normalized');
end

function text = valueText(value)
if ischar(value) || (isstring(value) && isscalar(value)), text = string(value);
else, text = string(jsonencode(value)); end
end

function yes = isNoiseSetting(id)
yes = ismember(id,["explorationNoise","smoothingNoise","explorationFloor","smoothingFloor","smoothingLimit"]);
end

function units = noiseUnits(spec)
units = "rad";
if isfield(spec,'variant') && isfield(spec.variant,'actionScale') && spec.variant.actionScale
    units = "agent x 0.01 rad";
end
end

function text = numbers(value)
% Recorded values at display precision; the trace files keep full precision.
if isempty(value), text = "none"; return; end
text = strjoin(compose("%.4g",double(value)),", ");
if numel(value)>1, text = "["+text+"]"; end
end

function setTelemetry(control,rows,message)
if isempty(rows)
    control.ColumnName = {'Availability'}; control.Data = {message};
else
    control.ColumnName = rows.Properties.VariableNames; control.Data = rows;
end
end

function [paths,texts] = leaves(value,prefix)
% Flatten recorded settings to dotted leaf paths with display text.
paths = strings(0,1); texts = strings(0,1);
if isstruct(value) && isscalar(value) && ~isempty(fieldnames(value))
    for name = string(fieldnames(value)).'
        child = name; if prefix~="", child = prefix+"."+name; end
        [p,t] = leaves(value.(name),child); paths = [paths; p]; texts = [texts; t]; %#ok<AGROW>
    end
elseif isnumeric(value) && ~isempty(value)
    paths = prefix; texts = numbers(value);
else
    paths = prefix; texts = string(jsonencode(value));
end
end

function grid = panelGrid(parent,titleText,color,row,column)
panel = uipanel(parent,'Title',titleText,'BackgroundColor',color,'FontWeight','bold');
panel.Layout.Row = row; panel.Layout.Column = column;
grid = uigridlayout(panel,[1 1]); grid.BackgroundColor = color; grid.Padding = 8; grid.RowSpacing = 8; grid.ColumnSpacing = 8;
end

function names = friendlyNames(names)
for k = 1:numel(names)
    switch names{k}
        case 'FinalErrorM', names{k} = 'Final error (m)';
        case 'MeanIncrementRad', names{k} = 'Mean increment (rad)';
        case 'SimulatedSeconds', names{k} = 'Simulated time (s)';
        otherwise, names{k} = regexprep(names{k},'([a-z])([A-Z])','$1 $2');
    end
end
end
