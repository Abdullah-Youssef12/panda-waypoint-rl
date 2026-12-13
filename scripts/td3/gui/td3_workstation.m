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
presets = uigridlayout(cg,[1 3]); presets.Layout.Column = [1 2];
presets.ColumnWidth = {110,'1x',150}; presets.Padding = [0 0 0 0];
uilabel(presets,'Text','Preset');
presetChoice = uidropdown(presets,'Items',{'baseline-defaults','dev-tuned-v1','dev-tuned-v2-reward', ...
    'p3-td3-300k-v2-lr3e-4-actorl2-0'});
uibutton(presets,'Text','Load preset','ButtonPushedFcn',@loadPreset);
note = uilabel(cg,'Text','Load preset applies its settings to the next run. Select a setting to read its help.', ...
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
telemetry = uitabgroup(tg);
curveTab = uitab(telemetry,'Title','Return');
learnerTab = uitab(telemetry,'Title','Learning');
eventsTab = uitab(telemetry,'Title','Events');
episodesTab = uitab(telemetry,'Title','Episodes');
returnAxes = uiaxes(uigridlayout(curveTab,[1 1])); emptyAxes(returnAxes,'Episode return','No run yet');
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
observationNote = uilabel(og,'Text','[i] Saved traces only. Playback does not pause learning.', ...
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
frameText = uitextarea(og,'Editable','off','Value',{'No recorded case yet.'});
checkpointText = uitextarea(og,'Editable','off','Value',checkpointLines());
cursor = gobjects(0); playClock = []; playFrom = 0;

dg = uigridlayout(diagnose,[4 2]); dg.RowHeight = {48,34,'1x',170}; dg.ColumnWidth = {'1x','2x'};
diagnosticNote = uilabel(dg,'Text',string(cards.notice),'WordWrap','on'); diagnosticNote.Layout.Column = [1 2];
searchBox = uieditfield(dg,'text','Placeholder','Search symptoms or evidence', ...
    'ValueChangingFcn',@(s,e) filterCards(string(e.Value)),'ValueChangedFcn',@(s,e) filterCards(string(s.Value)));
searchBox.Layout.Column = [1 2];
symptoms = uilistbox(dg,'ValueChangedFcn',@showDiagnostic);
diagnosticText = uitextarea(dg,'Editable','off');
rulesText = uitextarea(dg,'Editable','off','Value',ruleLines()); rulesText.Layout.Column = [1 2];

pg = uigridlayout(compare,[5 2]); pg.RowHeight = {56,34,'1x',40,105};
compareNote = uilabel(pg,'Text','[i] Selected run vs run 3 ckpt-0160083 on the same frozen 10 seed-201 full-route cases, starting at W1. Use the actual evaluated checkpoint; training and wiring smoke returns are secondary.', ...
    'WordWrap','on'); compareNote.Layout.Column = [1 2];
compareA = uidropdown(pg,'Items',{'No run yet'},'ItemsData',{''},'ValueChangedFcn',@showComparison);
compareB = uidropdown(pg,'Items',{'No run yet'},'ItemsData',{''},'ValueChangedFcn',@showComparison);
comparisonText = uitextarea(pg,'Editable','off'); comparisonText.Layout.Column = [1 2];
cloneButton = uibutton(pg,'Text','Copy settings to next run','Enable','off','ButtonPushedFcn',@cloneDraft);
uilabel(pg,'Text','Copy settings from the run in the header. Start training begins a new run.','WordWrap','on');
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
cg.RowHeight = {34,100,'1x',132,38,52}; cg.ColumnWidth = {'1.84x',620};
settingsTable.Parent = panelGrid(cg,'Next run settings',[0.96 0.98 1],3,1);
settingsHelp.Parent = panelGrid(cg,'Setting help',[1 1 1],3,2);
configText.Parent = panelGrid(cg,'Next run and saved settings',[0.96 0.97 0.98],4,[1 2]);
settingsTable.ColumnWidth = {210,220,'1x',120};
configText.FontName = 'Consolas'; configText.FontSize = 11;

trainMessage.Layout.Row = 1;
telemetry.Layout.Row = 2; telemetry.Layout.Column = 1;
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

og.RowHeight = {44,34,'1x',48,120}; og.ColumnWidth = {'1.84x',620};
replayPanel.Title = 'Saved Panda replay'; replayPanel.BorderType = 'line'; replayPanel.BackgroundColor = [1 1 1];
recordPanel = panelGrid(og,'Recorded case',[0.96 0.99 1],3,2); recordPanel.RowHeight = {175,'1x'};
replayStatus = td3ReplayStatus(recordPanel);
traceAxes.Parent = recordPanel; traceAxes.Layout.Row = 2; traceAxes.Layout.Column = 1;
frameText.Parent = panelGrid(og,'Recorded frame details',[0.96 0.97 0.98],5,1);
frameText.FontName = 'Consolas'; frameText.FontSize = 11;
checkpointText.Parent = panelGrid(og,'About checkpoints (choose in header)',[0.99 0.99 0.95],5,2); checkpointText.FontSize = 10;
scrub.MinorTicks = [];
speedLabel = uilabel(transport,'Text','Speed');
speedChoice = uidropdown(transport,'Items',{'0.25x','0.5x','1x','2x','4x'}, ...
    'ItemsData',[0.25 0.5 1 2 4],'Value',1,'Enable','off','ValueChangedFcn',@speedChanged);
cameraChoice = uidropdown(transport,'Items',{'3D view','Top (XY)','Front (XZ)','Side (YZ)'}, ...
    'ItemsData',1:4,'Enable','off','ValueChangedFcn',@cameraChanged);

symptoms.Parent = panelGrid(dg,'Symptoms',[1 1 1],3,1);
cardPanel = panelGrid(dg,'Inspect, decide & verify',[0.96 0.99 1],3,2); cardPanel.RowHeight = {28,'1x'};
diagnosticTitle = uilabel(cardPanel,'Text','Select a symptom','FontSize',15,'FontWeight','bold');
diagnosticText.Parent = cardPanel; diagnosticText.Layout.Row = 2; diagnosticText.Layout.Column = 1;
rulesText.Parent = panelGrid(dg,'Continue / Investigate / Stop',[0.99 0.99 0.95],4,[1 2]);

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

eg.RowHeight = {56,38,34,120,'1x',44,110};
evaluationTable.Parent = panelGrid(eg,'Development evaluations',[0.95 0.98 0.95],4,[1 2]);
caseTable.Parent = panelGrid(eg,'Recorded cases - select an evaluation above',[0.95 0.98 0.95],5,[1 2]);
for component = [settingsTable settingsHelp configText frameText checkpointText symptoms rulesText compareA compareB decisionText evaluationTable caseTable]
    component.Layout.Row = 1; component.Layout.Column = 1; component.Parent.RowHeight = {'1x'}; component.Parent.ColumnWidth = {'1x'};
end
td3_style(fig,[40 24 1780 1040]);
fig.AutoResizeChildren = 'off'; fig.SizeChangedFcn = @resizeApp; resizeApp();

showSettings(); showPhase(); filterCards(""); refresh();
tabs.SelectionChangedFcn = @selectTab;
playback = timer('ExecutionMode','fixedSpacing','Period',0.05,'BusyMode','drop', ...
    'TimerFcn',@playTick,'ErrorFcn',@(s,e) pauseReplay());
fig.UserData = struct('root',root,'showTests',showTests,'reloadButton',reloadButton,'tabs',tabs,'settings',settingsTable, ...
    'search',searchBox,'symptoms',symptoms,'status',status,'runChoice',runChoice, ...
    'level',level,'startButton',startButton,'stopButton',stopButton, ...
    'presetChoice',presetChoice,'loadPreset',@loadPreset,'playback',playback,'replayChoice',replayChoice, ...
    'replayButton',replayButton,'scrub',scrub,'playButton',playButton,'validateButton',validateButton, ...
    'configText',configText,'footer',footer,'compareA',compareA,'compareB',compareB,'caseTable',caseTable, ...
    'evaluationTable',evaluationTable,'checkpointChoice',checkpointChoice,'frameText',frameText, ...
    'speedChoice',speedChoice,'cameraChoice',cameraChoice,'replayStatus',replayStatus,'replayAxes',replayAxes,'traceAxes',traceAxes, ...
    'differenceTable',differenceTable,'comparisonDetails',comparisonDetails,'trainMessage',trainMessage, ...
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
            metrics.Data = td3HumanText(detail.summary);
            setTelemetry(learningTable,detail.learning,'No learner rows yet. NaN means no update, never zero loss.');
            setTelemetry(eventsTable,detail.events,'No recorded events yet.');
            setTelemetry(episodesTable,detail.episodes,'No recorded episodes yet.');
            if ~isempty(detail.episodes), episodesTable.ColumnName = friendlyNames(detail.episodes.Properties.VariableNames); end
            episodesTable.Tooltip = 'Start waypoint is the first target in this episode. Waypoints counts targets reached this episode; earlier targets were skipped. Older runs have no StartWaypoint column.';
            if isempty(detail.episodes)
                emptyAxes(returnAxes,'Episode return','No recorded episodes yet');
            else
                % Adapter supplies only complete, schema-checked telemetry rows.
                plot(returnAxes,detail.episodes.GlobalStep,detail.episodes.Return,'LineWidth',1.3,'Color',[0.10 0.43 0.76]);
                returnAxes.XTickMode = 'auto'; returnAxes.YTickMode = 'auto';
                returnAxes.XLimMode = 'auto'; returnAxes.YLimMode = 'auto';
                returnAxes.Visible = 'on'; grid(returnAxes,'on'); box(returnAxes,'on'); returnAxes.FontSize = 11; returnAxes.Color = [1 1 1];
                xlabel(returnAxes,'Environment steps'); ylabel(returnAxes,'Episode return (reward sum)');
            end
        elseif tabs.SelectedTab==evaluate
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
                    'replay any case in Observe (Greedy frozen entries). Export has no API yet.'],numel(detail.evaluationFolders));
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
                button.Tooltip = 'Unavailable: the contract defines no evidence export API.';
            otherwise
                button.Tooltip = char(snapshot.reason);
        end
    end

    function showSettings(varargin)
        settingRows = find(strcmp({cards.settings.level},'basic') | strcmp(level.Value,'Advanced'));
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
        setting = cards.settings(settingRows(event.Indices(1,1)));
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

    function loadPreset(varargin)
        try
            draft = td3DataAdapter("preset",root,string(presetChoice.Value));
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
        diagnosticText.Value = {['[?] ' card.title]; ''; ['Inspect: ' card.inspect]; ''; ...
            ['Decide & act: ' card.decision]; ''; ['Verify: ' card.verify]; ''; ...
            ['Relevant plots / metrics: ' card.metrics]; ''; ...
            char("Selected run: "+displayText(string(runChoice.Value))); ...
            'Use the Train and Observe tabs for recorded evidence. No automatic diagnosis or tuning.'};
    end

    function lines = ruleLines()
        lines = strings(0,1);
        for index = 1:numel(cards.rules)
            card = cards.rules(index);
            lines = [lines; string(card.icon)+" "+string(card.label)+": "+string(card.title); string(card.paragraphs); ""]; %#ok<AGROW>
        end
    end

    function lines = checkpointLines()
        lines = strings(0,1);
        for index = 1:numel(cards.checkpoints)
            card = cards.checkpoints(index);
            lines = [lines; string(card.title)+": "+strjoin(string(card.paragraphs)," ")]; %#ok<AGROW>
        end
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
            differenceTable.Data = cell(0,3); comparisonDetails.Value = {'No pair selected.'}; return;
        end
        a = td3DataAdapter("detail",root,string(compareA.Value));
        b = td3DataAdapter("detail",root,string(compareB.Value));
        lines = ["A: "+string(compareA.Value); "B: "+string(compareB.Value)]; differenceRows = cell(0,3);
        benchmarkA = td3DataAdapter("benchmark",root,string(compareA.Value));
        benchmarkB = td3DataAdapter("benchmark",root,string(compareB.Value));
        if numel(benchmarkB)>3, benchmarkB = benchmarkB(4:end); end % Target and baseline were already shown for A.
        lines = [lines; benchmarkA; "Run B frozen benchmark:"; benchmarkB];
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

    function cloneDraft(varargin)
        draft = detail.spec; draft.resumeFrom = '';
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
            emptyAxes(traceAxes,'Recorded trace','No saved trace loaded'); frameText.Value = {'No trace loaded for this run.'};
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
            observationNote.Text = displayText("[i] "+replay.label+" | "+replay.caseId+". Playback speed is local to this viewer and never pauses training.");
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
        state = strings(1,4);
        for j = 1:4
            state(j) = "W"+j+" pending";
            if j<frame.startWaypoint, state(j) = "W"+j+" skipped";
            elseif j<frame.startWaypoint+frame.completed, state(j) = "W"+j+" done";
            elseif j==frame.active
                state(j) = "W"+j+" active";
            end
        end
        frameText.Value = {char(compose('Step %d/%d | simulated time %.2f s | %s',index,replay.n,frame.time,replay.caseId)); ...
            char(strjoin(state,", ")); ...
            char(compose('Pose target W%d | distance %.4f m | dwell %d intervals',frame.active,frame.distance,frame.dwell)); ...
            char("Reward target waypoint: "+numbers(frame.rewardTarget)+" | recorded error: "+numbers(frame.recordedErrorM)+" m"); ...
            char("Applied increments (rad): "+numbers(frame.increment)); ...
            char("Reward: "+numbers(frame.reward)+" | outcome: "+frame.outcome+reasonText(frame.reason)); ...
            char("Reset pose: "+replay.resetSource); ...
            'Requested training actions already include MATLAB clipping; pre-clip exploration noise is unavailable.'};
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
        pauseReplay();
        if ~isempty(replay), replay.close(); replay = []; end
        for control = [playButton resetButton backButton stepButton], control.Enable = 'off'; end
        scrub.Enable = 'off'; scrub.Value = 0; traceMetric.Enable = 'off';
        speedChoice.Enable = 'off'; cameraChoice.Enable = 'off'; replayStatus.reset();
    end
    function speedChanged(varargin)
        if ~isempty(playback) && strcmp(playback.Running,'on'), playFrom = replayIndex; playClock = tic; end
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
            og.RowHeight = {34,34,'1x',54,112};
        else
            transport.RowHeight = {46,34}; transport.ColumnWidth = {86,64,64,64,48,84,112,'1x',180};
            controls = {playButton,resetButton,backButton,stepButton};
            for j = 1:4, controls{j}.Layout.Row = 1; controls{j}.Layout.Column = j; end
            scrub.Layout.Row = 1; scrub.Layout.Column = [5 9];
            speedLabel.Layout.Row = 2; speedLabel.Layout.Column = 1;
            speedChoice.Layout.Row = 2; speedChoice.Layout.Column = [2 3];
            cameraChoice.Layout.Row = 2; cameraChoice.Layout.Column = [4 6];
            traceMetric.Layout.Row = 2; traceMetric.Layout.Column = [7 9];
            og.RowHeight = {34,34,'1x',88,112};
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
        perform("export",string(runChoice.Value));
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

function text = reasonText(value)
% Termination reason only when the trace records one.
text = strtrim(strjoin(string(value)," "));
if text~="", text = " | reason: "+text; end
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
