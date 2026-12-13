function fig = td3_workstation(root,visible)
% One-window TD3 app: Configure, Train, Observe, Waypoints, Compare & Tune, Evaluate & Export.
% Training never runs on the UI thread; every launch goes through a confirmation.
arguments
    root (1,1) string = string(fileparts(fileparts(fileparts(fileparts(mfilename('fullpath'))))))
    visible (1,1) string {mustBeMember(visible,["on","off"])} = "on"
end
cards = td3HumanText(jsondecode(fileread(fullfile(root,'docs','td3','cards.json'))));
draft = td3DataAdapter("preset",root,"baseline-defaults");
snapshot = td3DataAdapter("snapshot",root);
detail = td3DataAdapter("detail",root,"");
polling = false; selectedSetting = "name"; selectedGraph = "Return"; selectedEval = 1;
replay = []; replayIndex = 0; replayKey = ""; replayLoaded = 0; loading = false; playback = [];
blue = [0.12 0.48 0.84]; green = [0.10 0.58 0.30]; red = [0.72 0.24 0.24]; grey = [0.30 0.32 0.36];
fig = uifigure('Name','MCT464 | TD3 workstation','Position',[40 24 1780 1040],'Theme','light','Color',[0.98 0.98 0.99], ...
    'Visible',visible,'CloseRequestFcn',@closeApp);
% Robotics show() needs legacy exploration, which refuses once any axes has a custom toolbar,
% and the graphs get pan/zoom toolbars: turn it on first. Later calls in show paths are no-ops.
enableLegacyExplorationModes(fig);
main = uigridlayout(fig,[4 1]);
main.RowHeight = {38,30,'1x',30}; main.Padding = 8; main.RowSpacing = 8;

% Header: which saved run you are looking at.
header = uigridlayout(main,[1 6]);
header.ColumnWidth = {36,'1x',114,84,220,142}; header.Padding = [0 0 0 0];
uilabel(header,'Text','Run','FontWeight','bold');
runChoice = uidropdown(header,'Items',{'No run yet'},'ItemsData',{''},'ValueChangedFcn',@refresh);
showTests = uicheckbox(header,'Text','Show test runs','Value',false,'ValueChangedFcn',@refresh);
showTests.Tooltip = 'Show the 600-step smoke checks too.';
uilabel(header,'Text','Checkpoint','FontWeight','bold','HorizontalAlignment','right');
checkpointChoice = uidropdown(header,'Items',{'No checkpoint yet'},'ItemsData',{''},'Enable','off', ...
    'Tooltip','Checkpoint used by Evaluate and Waypoints. Empty uses policy.mat.');
reloadButton = uibutton(header,'Text','Reload saved runs','ButtonPushedFcn',@refresh);
statusRow = uigridlayout(main,[1 2]); statusRow.ColumnWidth = {220,'1x'}; statusRow.Padding = 0;
status = uilabel(statusRow,'Text','No run selected','FontSize',16,'FontWeight','bold','FontColor',grey);
statusDetail = uilabel(statusRow,'Text','','FontColor',red);
tabs = uitabgroup(main);
configure = uitab(tabs,'Title','Configure');
trainTab = uitab(tabs,'Title','Train');
observe = uitab(tabs,'Title','Observe');
waypointsTab = uitab(tabs,'Title','Waypoints');
compare = uitab(tabs,'Title','Compare & Tune');
evaluate = uitab(tabs,'Title','Evaluate & Export');
footer = uilabel(main,'Text','Settings changes apply to the next run.','FontColor',grey);

% Configure: preset, settings with their help, and the three actions.
cg = uigridlayout(configure,[3 2]); cg.RowHeight = {72,'1x',40}; cg.ColumnWidth = {'1.84x',620};
presets = uigridlayout(cg,[2 3]); presets.RowHeight = {30,28}; presets.Layout.Column = [1 2];
presets.ColumnWidth = {110,'1x',150}; presets.Padding = 0;
uilabel(presets,'Text','Preset','FontWeight','bold');
presetIds = {'baseline-defaults','dev-tuned-v1','dev-tuned-v2-reward','p3-td3-300k-v2-lr3e-4-actorl2-0','p6-td3-300k-smooth-fast'};
presetNames = {'Baseline: short check','Development: first tuning','Development: reward tuning','Run 3: 300k steps, actor L2 off', ...
    'Run 6: smoother, faster, more waypoints (300k)'};
presetDescriptions = ["Fixed 600-step smoke check with the baseline defaults."; ...
    "Saved first development tuning settings."; ...
    "Saved reward-tuning settings (TD3 reward scale differs from the shared baseline)."; ...
    "Saved 300k-step spec: learning rates 0.0003, actor L2 regularization 0."; ...
    "Run 5's settings plus smoothing (each move blends 30% new, 70% last), the waypoint number hidden so it can chain any number of points, and fewer learning updates per step for speed."];
presetChoice = uidropdown(presets,'Items',presetNames,'ItemsData',presetIds,'ValueChangedFcn',@previewPreset);
applyPresetButton = uibutton(presets,'Text','Apply preset','ButtonPushedFcn',@loadPreset);
presetExplanation = uilabel(presets,'Text',presetDescriptions(1),'FontColor',grey);
presetExplanation.Layout.Row = 2; presetExplanation.Layout.Column = [1 3];
settingsTable = uitable(panelGrid(cg,'Settings',[0.96 0.98 1],2,1), ...
    'ColumnName',{'Setting','Next run (edit)','Selected run','Units'}, ...
    'ColumnEditable',[false true false false],'RowName',{},'ColumnWidth',{210,220,'1x',190}, ...
    'CellSelectionCallback',@settingHelp,'CellEditCallback',@editSetting);
settingsHelp = uitextarea(panelGrid(cg,'Setting help',[1 1 1],2,2),'Editable','off');
actions = uigridlayout(cg,[1 4]); actions.Layout.Row = 3; actions.Layout.Column = [1 2]; actions.Padding = 0;
startButton = uibutton(actions,'Text','Start new run','Enable','off','ButtonPushedFcn',@startRun, ...
    'Tooltip','Checks the settings, then asks before launching a background MATLAB worker.');
shortCheckButton = uibutton(actions,'Text','Run a short check','ButtonPushedFcn',@shortCheck, ...
    'Tooltip','Loads the 600-step smoke preset, checks it, then asks before launching.');
uibutton(actions,'Text','Open in MATLAB','ButtonPushedFcn',@openSettingFile, ...
    'Tooltip','Opens the selected setting''s source file at its line.');
uibutton(actions,'Text','Show in code','ButtonPushedFcn',@showSettingCode, ...
    'Tooltip','Highlights the selected setting''s source lines in the MATLAB editor.');

% Train: one graph at a time with a few highlights; run status on the right.
tg = uigridlayout(trainTab,[1 2]); tg.ColumnWidth = {'1.84x',620};
graphPanel = uigridlayout(tg,[3 1]); graphPanel.RowHeight = {34,'1x',78}; graphPanel.Padding = 0;
graphButtons = uigridlayout(graphPanel,[1 7]); graphButtons.Padding = 0;
graphNames = {'Return','Success','Waypoints','Failures','Speed','Final error','Learning'};
graphControls = gobjects(1,numel(graphNames));
for gk = 1:numel(graphNames)
    graphControls(gk) = uibutton(graphButtons,'Text',graphNames{gk},'ButtonPushedFcn',@(button,event) selectGraph(string(button.Text)));
end
returnAxes = uiaxes(graphPanel); emptyAxes(returnAxes,'Training graph','No run yet');
highlights = uilabel(graphPanel,'Text','','FontSize',13,'VerticalAlignment','top','WordWrap','on');
runPanel = panelGrid(tg,'Recorded run status',[0.96 0.98 1],1,2); runPanel.RowHeight = {34,'1x'};
stopButton = uibutton(runPanel,'Text','Stop run','Enable','off','ButtonPushedFcn',@stopRun, ...
    'Tooltip','Asks the running worker to stop safely after its next checkpoint.');
metrics = uitable(runPanel,'ColumnName',{'Recorded metric','Value'},'RowName',{},'ColumnWidth',{'1x','1x'});

% Observe: load one saved trace, then play it.
og = uigridlayout(observe,[3 2]); og.RowHeight = {34,'1x',54}; og.ColumnWidth = {'1.84x',620};
loadRow = uigridlayout(og,[1 2]); loadRow.ColumnWidth = {'1x',170}; loadRow.Padding = 0; loadRow.Layout.Column = [1 2];
replayChoice = uidropdown(loadRow,'Items',{'No saved trace yet'},'ItemsData',0,'Enable','off','ValueChangedFcn',@replayChoiceChanged);
replayButton = uibutton(loadRow,'Text','Load saved trace','Enable','off','ButtonPushedFcn',@replayRun);
replayPanel = uipanel(og,'Title','Saved Panda replay','BackgroundColor',[1 1 1]); % show() takes the axes out of grid sizing.
replayAxes = uiaxes(replayPanel,'Tag','td3-replay-axes','Units','normalized','OuterPosition',[0 0 1 1]);
emptyAxes(replayAxes,'Saved Panda replay','Choose a trace, then Load saved trace');
recordPanel = panelGrid(og,'Recorded case',[0.96 0.99 1],2,2); recordPanel.RowHeight = {175,'1x'};
replayStatus = td3ReplayStatus(recordPanel);
traceAxes = uiaxes(recordPanel); emptyAxes(traceAxes,'Recorded trace','No saved trace loaded');
transport = uigridlayout(og,[1 9]); transport.Layout.Column = [1 2]; transport.Padding = 0;
playButton = uibutton(transport,'Text','Play','Enable','off','ButtonPushedFcn',@togglePlay);
resetButton = uibutton(transport,'Text','Reset','Enable','off','ButtonPushedFcn',@(s,e) seek(0));
backButton = uibutton(transport,'Text','Back','Enable','off','ButtonPushedFcn',@(s,e) stepBy(-1));
stepButton = uibutton(transport,'Text','Step','Enable','off','ButtonPushedFcn',@(s,e) stepBy(1));
scrub = uislider(transport,'Limits',[0 1],'Enable','off','ValueChangedFcn',@(s,e) seek(round(s.Value)));
scrub.MinorTicks = [];
speedLabel = uilabel(transport,'Text','Speed');
speedChoice = uidropdown(transport,'Items',{'0.25x','0.5x','1x','2x','4x'}, ...
    'ItemsData',[0.25 0.5 1 2 4],'Value',1,'Enable','off','ValueChangedFcn',@speedChanged);
cameraChoice = uidropdown(transport,'Items',{'3D view','Top (XY)','Front (XZ)','Side (YZ)'}, ...
    'ItemsData',1:4,'Enable','off','ValueChangedFcn',@cameraChanged);
traceMetric = uidropdown(transport,'Items',{'Error (m)','Dwell (intervals)','Applied increments (rad)','Requested increments (rad)'}, ...
    'Enable','off','ValueChangedFcn',@plotTrace);
orbitPoint = []; orbitDegreesPerPixel = 0.6;

% Waypoints: click points in the task box; only the selected run's agent drives the arm.
waypoints = td3WaypointsTab(waypointsTab,root,@() deal(string(runChoice.Value),string(checkpointChoice.Value)),@say);
cursor = gobjects(0); playClock = []; playFrom = 0;

% Compare & Tune: two runs, their frozen tests, and what differs.
pg = uigridlayout(compare,[3 2]); pg.RowHeight = {110,'1x',40};
pickA = panelGrid(pg,'Run A',[0.97 0.95 1],1,1); pickA.RowHeight = {32,32};
pickB = panelGrid(pg,'Run B',[0.97 0.95 1],1,2); pickB.RowHeight = {32,32};
compareA = uidropdown(pickA,'Items',{'No run yet'},'ItemsData',{''},'ValueChangedFcn',@showComparison);
testA = uidropdown(pickA,'Items',{'No saved test'},'ItemsData',{''},'Enable','off','ValueChangedFcn',@showComparison);
compareB = uidropdown(pickB,'Items',{'No run yet'},'ItemsData',{''},'ValueChangedFcn',@showComparison);
testB = uidropdown(pickB,'Items',{'No saved test'},'ItemsData',{''},'Enable','off','ValueChangedFcn',@showComparison);
metricsGrid = panelGrid(pg,'Frozen test metrics',[1 1 1],2,1); metricsGrid.RowHeight = {'1x',44};
testMetrics = uitable(metricsGrid,'ColumnName',{'Metric','Test A','Test B'},'RowName',{},'ColumnWidth',{'1x','1x','1x'});
testMatch = uilabel(metricsGrid,'Text','Choose two saved tests.','WordWrap','on');
differenceTable = uitable(panelGrid(pg,'Settings that differ',[1 1 1],2,2), ...
    'ColumnName',{'Setting','Run A','Run B'},'RowName',{},'ColumnWidth',{'1x','1x','1x'});
cloneButton = uibutton(pg,'Text','Copy Run A settings to next run','Enable','off','ButtonPushedFcn',@cloneDraft, ...
    'Tooltip','Copies Run A''s saved settings into Configure. Change one thing, then Start new run.');
cloneButton.Layout.Row = 3; cloneButton.Layout.Column = 1;

% Evaluate & Export: run the frozen development test, export, open a test's cases.
eg = uigridlayout(evaluate,[2 1]); eg.RowHeight = {40,'1x'};
evalActions = uigridlayout(eg,[1 4]); evalActions.ColumnWidth = {'1x',90,'1x','1x'}; evalActions.Padding = 0;
evalButton = uibutton(evalActions,'Text','Evaluate development cases','Enable','off','ButtonPushedFcn',@evaluateRun);
exportFormat = uidropdown(evalActions,'Items',{'CSV','JSON','MAT'},'Tooltip','Export format; original files are always included.');
exportButton = uibutton(evalActions,'Text','Export recorded evidence','Enable','off','ButtonPushedFcn',@exportRun);
openCasesButton = uibutton(evalActions,'Text','Open cases file','Enable','off','ButtonPushedFcn',@openCases, ...
    'Tooltip','Opens the selected test''s per-case results (episodes.csv) in the MATLAB editor.');
evaluationTable = uitable(panelGrid(eg,'Development evaluations',[0.95 0.98 0.95],2,1),'RowName',{}, ...
    'CellSelectionCallback',@selectEvaluation);

td3_style(fig,[40 24 1780 1040]);
fig.AutoResizeChildren = 'off'; fig.SizeChangedFcn = @resizeApp; resizeApp();
showSettings(); refresh();
tabs.SelectionChangedFcn = @selectTab;
playback = timer('ExecutionMode','fixedSpacing','Period',0.05,'BusyMode','drop', ...
    'TimerFcn',@playTick,'ErrorFcn',@(s,e) pauseReplay());
fig.UserData = struct('root',root,'showTests',showTests,'reloadButton',reloadButton,'tabs',tabs,'settings',settingsTable, ...
    'settingsHelp',settingsHelp,'status',status,'runChoice',runChoice,'startButton',startButton,'stopButton',stopButton, ...
    'shortCheckButton',shortCheckButton,'presetExplanation',presetExplanation,'applyPresetButton',applyPresetButton, ...
    'showSettingCode',@showSettingCode,'presetChoice',presetChoice,'loadPreset',@loadPreset,'draft',@() draft, ...
    'playback',playback,'replayChoice',replayChoice,'replayButton',replayButton,'scrub',scrub,'playButton',playButton, ...
    'footer',footer,'compareA',compareA,'compareB',compareB,'testA',testA,'testB',testB,'testMetrics',testMetrics, ...
    'testMatch',testMatch,'evaluationTable',evaluationTable,'checkpointChoice',checkpointChoice, ...
    'exportFormat',exportFormat,'exportButton',exportButton,'openCasesButton',openCasesButton,'casesFile',@casesFile, ...
    'speedChoice',speedChoice,'cameraChoice',cameraChoice,'replayStatus',replayStatus,'replayAxes',replayAxes,'traceAxes',traceAxes, ...
    'differenceTable',differenceTable,'orbitDegreesPerPixel',orbitDegreesPerPixel,'graphControls',graphControls, ...
    'trainAxes',returnAxes,'highlights',highlights,'metrics',metrics,'waypoints',waypoints);
% Saved data is reloaded only on user action; idle viewers own no polling timer.

    function refresh(varargin)
        if polling || ~isvalid(fig), return; end
        polling = true; finish = onCleanup(@() endPoll());
        try
            snapshot = td3DataAdapter("snapshot",root);
            updateRunList(runChoice); updateRunList(compareA); updateRunList(compareB);
            detail = td3DataAdapter("detail",root,string(runChoice.Value)); selectedEval = 1;
            showStatus();
            setCapability(startButton,'start'); setCapability(stopButton,'stop');
            setCapability(evalButton,'evaluate'); setCapability(exportButton,'export');
            shortCheckButton.Enable = startButton.Enable;
            if isempty(detail.checkpoints)
                checkpointChoice.Items = {'No checkpoint yet'}; checkpointChoice.ItemsData = {''};
                checkpointChoice.Enable = 'off';
            else
                old = string(checkpointChoice.Value); checkpointChoice.Items = cellstr(td3CheckpointLabels(detail.checkpoints));
                checkpointChoice.ItemsData = cellstr(detail.checkpoints); checkpointChoice.Enable = 'on';
                if ismember(old,detail.checkpoints), checkpointChoice.Value = char(old); else, checkpointChoice.Value = checkpointChoice.ItemsData{end}; end
            end
            cloneButton.Enable = onOff(~isempty(fieldnames(detail.spec)));
            updateReplayList();
            renderSelectedTab();
        catch err
            status.Text = 'Reload failed'; status.FontColor = red;
            say(err.message,true);
            for button = [startButton shortCheckButton stopButton replayButton evalButton exportButton]
                button.Enable = 'off';
            end
        end
    end

    function showStatus()
        state = replace(string(detail.state),"_"," ");
        if strlength(string(runChoice.Value))==0, state = "No run selected"; end
        if strlength(state)>0, state = upper(extractBefore(state,2))+extractAfter(state,1); end
        status.Text = state; status.FontColor = grey;
        if ismember(detail.state,["completed","complete"])
            status.FontColor = green;
        elseif ismember(detail.state,["starting","running","stopping"])
            status.FontColor = blue;
        elseif ismember(detail.state,["failed","interrupted","error"])
            status.FontColor = red;
        end
        status.Tooltip = char(displayText(string(detail.reason)));
        statusDetail.Text = '';
        if ~isempty(snapshot.locks), statusDetail.Text = "Run lock held: "+displayText(strjoin(snapshot.locks,", ")); end
        runChoice.Tooltip = char(string(runChoice.Value));
    end

    function selectTab(varargin)
        if tabs.SelectedTab~=observe, pauseReplay(); end
        say("",false); % a message belongs to the tab that raised it
        renderSelectedTab();
    end

    function renderSelectedTab()
        % Plot and table work belongs to the visible tab, never an idle timer.
        if tabs.SelectedTab==configure
            showSettings();
        elseif tabs.SelectedTab==trainTab
            data = td3TrainData(detail);
            rows = td3HumanText([data.summary; {'Variant',char(detail.variantText)}]);
            raw = ~cellfun(@isempty,regexp(string(rows(:,1)),'^[a-z]\w*$','once')); % internal state keys
            metrics.Data = rows(~raw,:);
            plotTraining(data);
        elseif tabs.SelectedTab==evaluate
            showEvaluations();
        elseif tabs.SelectedTab==waypointsTab
            waypoints.render();
        elseif tabs.SelectedTab==compare
            if isempty(compareA.Value), compareA.Value = runChoice.Value; end
            if isempty(compareB.Value) && ~isempty(compareA.Value)
                others = setdiff(string(compareB.ItemsData),["" string(compareA.Value)],'stable');
                baseline = "td3-dev-20261212-100303-651";
                if ismember(baseline,others), compareB.Value = char(baseline);
                elseif ~isempty(others), compareB.Value = char(others(1)); end
            end
            showComparison();
        end
    end

    function selectGraph(name)
        selectedGraph = name; plotTraining(td3TrainData(detail));
    end
    function plotTraining(data)
        for button = graphControls
            button.FontWeight = 'normal'; button.BackgroundColor = [0.96 0.96 0.96]; button.FontColor = [0.15 0.15 0.15];
            if string(button.Text)==selectedGraph, button.FontWeight = 'bold'; button.BackgroundColor = blue; button.FontColor = [1 1 1]; end
        end
        index = find(string({data.graphs.name})==selectedGraph,1);
        if isempty(index)
            emptyAxes(returnAxes,selectedGraph,'No recorded values for this graph'); highlights.Text = ''; return;
        end
        graph = data.graphs(index); legend(returnAxes,'off');
        plot(returnAxes,graph.x,graph.y,'LineWidth',1.3);
        returnAxes.XTickMode = 'auto'; returnAxes.YTickMode = 'auto';
        returnAxes.XLimMode = 'auto'; returnAxes.YLimMode = 'auto';
        grid(returnAxes,'on'); box(returnAxes,'on');
        xlabel(returnAxes,'Environment steps'); ylabel(returnAxes,graph.units); title(returnAxes,selectedGraph);
        if size(graph.y,2)>1, legend(returnAxes,cellstr(replace(string(graph.labels),"_"," ")),'Interpreter','none','Location','best'); end
        graphTools(returnAxes);
        highlights.Text = graphHighlights(graph);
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
    end

    function showSettings(varargin)
        data = cell(numel(cards.settings),4);
        for row = 1:numel(cards.settings)
            setting = cards.settings(row);
            proposed = draftValue(string(setting.id)); actual = "";
            if isfield(detail.config,setting.id), actual = valueText(detail.config.(setting.id)); end
            units = string(setting.units);
            if isNoiseSetting(string(setting.id)), units = noiseLabel(); end
            data(row,:) = {setting.label,char(proposed),char(actual),char(units)};
        end
        settingsTable.Data = data;
        row = find(string({cards.settings.id})==selectedSetting,1); if isempty(row), row = 1; end
        settingHelp([],struct('Indices',[row 1]));
    end

    function settingHelp(~,event)
        if isempty(event.Indices), return; end
        setting = cards.settings(event.Indices(1,1)); selectedSetting = string(setting.id);
        units = string(setting.units); if isNoiseSetting(selectedSetting), units = noiseLabel(); end
        settingsHelp.FontName = 'Segoe UI';
        settingsHelp.Value = [string(setting.label); "Units: "+units; ""; string(setting.meaning); ""; ...
            "Why it matters: "+string(setting.why); ""; "Valid range: "+string(setting.validRange)];
    end
    function units = noiseLabel()
        % Noise is in rad, or agent units (x 0.01 rad) under action scaling; say so when the two runs differ.
        units = noiseUnits(draft);
        if noiseUnits(detail.config)~=units, units = units+" / "+noiseUnits(detail.config); end
    end

    function editSetting(~,event)
        setting = cards.settings(event.Indices(1));
        if ~setting.editable
            say(string(setting.label)+" is read-only here.",true);
        else
            candidate = draft; value = string(event.NewData);
            if islogical(draft.(setting.id))
                if ~ismember(lower(value),["true","false"])
                    say("Monitor must be true or false.",true); showSettings(); return;
                end
                candidate.(setting.id) = lower(value)=="true";
            elseif isnumeric(draft.(setting.id))
                candidate.(setting.id) = str2double(value);
            else
                candidate.(setting.id) = char(value);
            end
            problems = td3DataAdapter("validate",root,candidate);
            if isempty(problems)
                draft = candidate; say("Next-run settings updated.",false);
            else
                say(strjoin(problems," "),true);
            end
        end
        showSettings();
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
            say(err.message,true);
        end
    end
    function showSettingCode(varargin)
        % Highlights the setting's lines in the MATLAB editor; the help panel stays descriptive.
        try
            [file,line,code,sourceNote] = td3SettingSource(root,selectedSetting);
            [~,name,ext] = fileparts(file);
            say(["Showing "+name+ext+", line "+line+" in the MATLAB editor."; sourceNote(sourceNote~="")],false);
            if ~usejava('desktop'), return; end % no editor in batch runs
            doc = matlab.desktop.editor.openDocument(char(file));
            doc.Selection = [line 1 line+max(1,numel(code))-1 Inf];
        catch err
            say(err.message,true);
        end
    end
    function shortCheck(varargin)
        presetChoice.Value = 'baseline-defaults';
        draft = td3DataAdapter("preset",root,"baseline-defaults"); previewPreset(); showSettings();
        startRun(); % Same checks and confirmation as Start new run.
    end
    function loadPreset(varargin)
        try
            draft = td3DataAdapter("preset",root,string(presetChoice.Value)); previewPreset();
            showSettings(); say("Preset applied to the next run.",false);
        catch err
            say(err.message,true);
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

    function startRun(varargin)
        % Start new run: range checks, then the backend's run checks, then a confirmation.
        problems = td3DataAdapter("validate",root,draft);
        if ~isempty(problems)
            say(strjoin(problems," "),true); uialert(fig,displayText(strjoin(problems,newline)),'Fix these settings first'); return;
        end
        try
            checks = td3DataAdapter("preflight",root,draft);
        catch err
            say(err.message,true); return;
        end
        failed = strcmpi(string(checks.Status),'fail');
        if any(failed)
            failures = displayText(string(checks.Check(failed))+": "+string(checks.Detail(failed)));
            say("Run checks failed: "+strjoin(failures," | "),true); uialert(fig,strjoin(failures,newline),'Run checks failed'); return;
        end
        lines = ["Name: "+string(draft.name)+"  ("+string(draft.mode)+")"; ...
            "Budget: "+draft.budget+" environment steps, checkpoint every "+draft.checkpointEvery; ...
            "Variant: "+td3DataAdapter("variant",root,draft); ...
            "Run checks passed ("+height(checks)+")."];
        if ~isempty(fieldnames(draft.rewardOverrides))
            lines(end+1) = "TD3 reward settings: returns are on a different scale from the shared baseline.";
        end
        if ~isempty(snapshot.locks), lines = ["Another run is still working:"; snapshot.locks; ""; lines]; end
        choice = uiconfirm(fig,displayText(strjoin(lines,newline)),'Start a new run?', ...
            'Options',{'Start','Cancel'},'DefaultOption',2,'CancelOption',2);
        if strcmp(choice,'Start'), perform("start",draft); end
    end

    function stopRun(varargin)
        perform("stop",string(runChoice.Value));
    end

    function showEvaluations()
        if isempty(detail.evaluations)
            evaluationTable.ColumnName = {'Development evaluations'};
            evaluationTable.Data = {'No evaluation of this run yet. Pick a checkpoint in the header, then Evaluate development cases.'};
            openCasesButton.Enable = 'off'; return;
        end
        e = detail.evaluations;
        result = e.Successes+" / "+e.Cases; result(e.Successes=="" | ismissing(e.Successes)) = "";
        names = {'Test','Status','Checkpoint','Successes','Waypoints','Median final error (m)'};
        evaluationTable.Data = table(displayText(e.Evaluation),e.Status,e.Checkpoint,result,e.Waypoints, ...
            e.("Median final error (m)"),'VariableNames',names);
        evaluationTable.ColumnName = names;
        selectedEval = min(selectedEval,height(e));
        openCasesButton.Enable = onOff(isfile(casesFile()));
    end
    function selectEvaluation(~,event)
        if isempty(event.Indices) || isempty(detail.evaluationFolders), return; end
        selectedEval = event.Indices(1,1); openCasesButton.Enable = onOff(isfile(casesFile()));
    end
    function file = casesFile()
        file = "";
        if isempty(detail.evaluationFolders), return; end
        file = fullfile(detail.evaluationFolders(min(selectedEval,end)),"episodes.csv");
    end
    function openCases(varargin)
        file = casesFile();
        if isfile(file), edit(char(file)); else, say("This test has no cases file yet.",true); end
    end

    function showComparison(varargin)
        compareA.Tooltip = char(string(compareA.Value)); compareB.Tooltip = char(string(compareB.Value));
        if isempty(compareA.Value) || isempty(compareB.Value)
            differenceTable.Data = cell(0,3); testMetrics.Data = cell(0,3);
            testMatch.Text = 'Choose Run A and Run B.'; testMatch.FontColor = grey; cloneButton.Enable = 'off'; return;
        end
        a = td3DataAdapter("detail",root,string(compareA.Value));
        b = td3DataAdapter("detail",root,string(compareB.Value));
        updateTestChoice(testA,a); updateTestChoice(testB,b);
        result = td3CompareTests(string(testA.Value),string(testB.Value));
        testMetrics.Data = result.rows; testMatch.Text = displayText(result.note(1));
        testMatch.Tooltip = char(strjoin(displayText(result.note),newline));
        testMatch.FontColor = green; if ~result.matched, testMatch.FontColor = red; end
        testA.Tooltip = char(string(testA.Value)); testB.Tooltip = char(string(testB.Value));
        cloneButton.Enable = onOff(~isempty(fieldnames(a.spec)));
        [pa,ta] = leaves(td3HumanText(a.config),""); [pb,tb] = leaves(td3HumanText(b.config),""); rows = cell(0,3);
        for leaf = union(pa,pb,'stable').' % Leaf settings, so one changed option is one line.
            if startsWith(leaf,["resume","source","approvalNote"]) || contains(leaf,"Digest"), continue; end % run bookkeeping, not settings
            av = "-"; bv = av;
            if any(pa==leaf), av = ta(find(pa==leaf,1)); end
            if any(pb==leaf), bv = tb(find(pb==leaf,1)); end
            if av ~= bv, rows(end+1,:) = {char(humanKey(leaf)),char(av),char(bv)}; end %#ok<AGROW>
        end
        if isempty(rows), rows = {'No settings differ','',''}; end
        differenceTable.Data = rows;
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

    function cloneDraft(varargin)
        saved = td3DataAdapter("detail",root,string(compareA.Value));
        draft = saved.spec; draft.resumeFrom = '';
        name = char(draft.name); draft.name = [name(1:min(numel(name),40)) '-variant'];
        tabs.SelectedTab = configure; showSettings();
        say("Run A settings copied to the next run. Change one thing, then Start new run.",false);
    end

    function updateReplayList()
        old = replayChoice.Value;
        if isempty(detail.replays)
            replayChoice.Items = {'No saved trace yet'}; replayChoice.ItemsData = 0;
            replayChoice.Enable = 'off';
        else
            replayChoice.Items = cellstr(displayText(string({detail.replays.label}))); replayChoice.ItemsData = 1:numel(detail.replays);
            if isnumeric(old) && ismember(old,replayChoice.ItemsData), replayChoice.Value = old; end
            replayChoice.Enable = 'on';
        end
        if ~isempty(replay) && replayKey~=string(runChoice.Value)
            releaseReplay(); emptyAxes(replayAxes,'Saved Panda replay','Choose a trace, then Load saved trace');
            emptyAxes(traceAxes,'Recorded trace','No saved trace loaded');
        end
        loadState();
    end
    function loadState()
        % Load is pressable only when the chosen trace is not the one already shown.
        if loading, return; end
        isLoaded = ~isempty(replay) && replayKey==string(runChoice.Value) && isequal(replayLoaded,replayChoice.Value);
        replayButton.Text = 'Load saved trace';
        if isLoaded, replayButton.Text = 'Loaded'; end
        replayButton.Enable = onOff(~isempty(detail.replays) && snapshot.capabilities.replay && ~isLoaded);
    end
    function replayChoiceChanged(varargin)
        loadState();
    end
    function replayRun(varargin)
        if loading || isempty(detail.replays), return; end
        loading = true; replayButton.Enable = 'off'; replayButton.Text = 'Loading...';
        replayChoice.Enable = 'off'; drawnow;
        try
            releaseReplay();
            item = detail.replays(replayChoice.Value);
            replayChoice.Tooltip = char(string(item.source));
            replay = td3DataAdapter("replay",root,item,replayAxes); title(replayAxes,"");
            replayKey = string(runChoice.Value); replayLoaded = replayChoice.Value; replayIndex = 0;
            scrub.Limits = [0 max(1,replay.n)]; scrub.MajorTicks = unique(round(linspace(0,replay.n,5))); playback.Period = replay.dt;
            for control = [playButton resetButton backButton stepButton], control.Enable = 'on'; end
            scrub.Enable = 'on'; traceMetric.Enable = 'on'; speedChoice.Enable = 'on'; cameraChoice.Enable = 'on'; cameraChoice.Value = 1;
            rotate3d(fig,'off'); replayAxes.Interactions = [];
            fig.WindowButtonDownFcn = @beginOrbit;
            fig.WindowButtonMotionFcn = @dragOrbit; fig.WindowButtonUpFcn = @endOrbit;
            seek(0); plotTrace();
            say("Loaded "+displayText(string(replay.label))+". Press Play; drag the 3D view to rotate.",false);
        catch err
            releaseReplay(); say(err.message,true);
        end
        loading = false; replayChoice.Enable = onOff(~isempty(detail.replays)); loadState();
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
        if size(values,2)==1, traceAxes.Children(1).Color = blue; end
        xlabel(traceAxes,'Episode step'); ylabel(traceAxes,metric);
        grid(traceAxes,'on'); box(traceAxes,'on'); traceAxes.FontSize = 11; traceAxes.Color = [1 1 1];
        title(traceAxes,'Recorded trace');
        if size(values,2)==7, legend(traceAxes,cellstr(compose("Joint %d",1:7)),'Location','best');
        else, legend(traceAxes,'off'); end
        graphTools(traceAxes);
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
            pauseReplay(); say("Playback: "+string(err.message),true);
        end
    end
    function pauseReplay()
        if ~isempty(playback) && isvalid(playback), stop(playback); end
        if isvalid(playButton), playButton.Text = 'Play'; end
    end
    function releaseReplay()
        pauseReplay(); orbitPoint = [];
        if ~isempty(replay), replay.close(); replay = []; end
        replayLoaded = 0;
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
        side = 420; unitsWidth = 150; if wide, side = 620; unitsWidth = 190; end
        settingsTable.ColumnWidth = {210,220,'1x',unitsWidth};
        for grid = [cg tg og], grid.ColumnWidth = {'1.84x',side}; end
        if wide
            transport.RowHeight = {46}; transport.ColumnWidth = {86,64,64,64,'1x',48,84,112,180};
            controls = {playButton,resetButton,backButton,stepButton,scrub,speedLabel,speedChoice,cameraChoice,traceMetric};
            for j = 1:numel(controls), controls{j}.Layout.Row = 1; controls{j}.Layout.Column = j; end
            og.RowHeight = {34,'1x',54};
        else
            transport.RowHeight = {46,34}; transport.ColumnWidth = {86,64,64,64,48,84,112,'1x',180};
            controls = {playButton,resetButton,backButton,stepButton};
            for j = 1:4, controls{j}.Layout.Row = 1; controls{j}.Layout.Column = j; end
            scrub.Layout.Row = 1; scrub.Layout.Column = [5 9];
            speedLabel.Layout.Row = 2; speedLabel.Layout.Column = 1;
            speedChoice.Layout.Row = 2; speedChoice.Layout.Column = [2 3];
            cameraChoice.Layout.Row = 2; cameraChoice.Layout.Column = [4 6];
            traceMetric.Layout.Row = 2; traceMetric.Layout.Column = [7 9];
            og.RowHeight = {34,'1x',88};
        end
    end
    function evaluateRun(varargin)
        source = string(checkpointChoice.Value); if source=="", source = "policy.mat"; end
        choice = uiconfirm(fig,displayText("Evaluate "+string(runChoice.Value)+" / "+source+ ...
            " on the 10 seed-201 development cases in a background MATLAB? No learning, no exploration; seed 301 is not used."), ...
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
            say("Exported "+numel(manifest.files)+" files to "+destination,false);
        catch err
            say(string(err.message)+" Destination: "+destination,true);
        end
    end
    function keepGoing = exportProgress(progress,fraction,file)
        progress.Value = fraction; progress.Message = char(file); drawnow;
        keepGoing = ~progress.CancelRequested;
    end
    function say(message,problem)
        % One plain message line: grey for news, red for problems.
        footer.Text = strjoin(displayText(string(message))," ");
        footer.FontColor = grey; if problem, footer.FontColor = red; end
    end
    function value = displayText(value)
        value = regexprep(string(td3HumanText(value)),'\[(i|!)\]\s*','');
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
            say(message,false); refresh();
        catch err
            say(err.message,true);
        end
    end
    function closeApp(varargin)
        releaseReplay();
        if ~isempty(playback) && isvalid(playback), delete(playback); end
        delete(fig); % Closing the viewer never claims to stop a training worker.
    end
end

function text = graphHighlights(graph)
% Two or three plain bullets for the selected graph.
unit = "";
switch graph.name
    case "Success", unit = " %";
    case "Waypoints", unit = " targets";
    case "Speed", unit = " steps/s";
    case "Final error", unit = " m";
end
y = graph.y;
if size(y,2)>1
    last = find(any(isfinite(y),2),1,'last');
    if isempty(last), text = "• No recorded values yet"; return; end
    [values,order] = sort(y(last,:),'descend','MissingPlacement','last');
    labels = regexprep(replace(string(graph.labels(order)),"_"," "),'([a-z])([A-Z0-9])','$1 $2');
    keep = (1:min(3,numel(values))).'; labels = labels(keep); labels = labels(:); values = values(keep); values = values(:);
    text = "• "+labels+": "+compose("%.3g",values)+unit;
    if graph.name=="Failures", text = "• "+labels+": "+compose("%d",round(values))+" in the last 20 attempts"; end
    text = strjoin(text,newline); return;
end
ok = isfinite(y); v = y(ok); x = graph.x(ok);
if isempty(v), text = "• No recorded values yet"; return; end
if ismember(graph.name,["Return","Final error"]) % raw per-episode values: average 20
    latest = mean(v(max(1,end-19):end)); first = mean(v(1:min(20,end))); window = " (mean of 20)";
else % already a trailing-20 average
    latest = v(end); first = v(min(20,end)); window = "";
end
if graph.name=="Failures" % counts in the last 20 attempts: lower is better, no "Best"
    [fewest,at] = min(v);
    text = strjoin(["• Now: "+round(latest)+" in the last 20 attempts"; ...
        "• At the start: "+round(first)+" in the last 20 attempts"; ...
        "• Fewest: "+round(fewest)+" at "+steps(x(at))],newline); return;
end
if graph.name=="Final error", [best,at] = min(v); else, [best,at] = max(v); end
text = strjoin(["• Now: "+compose("%.3g",latest)+unit+window; ...
    "• At the start: "+compose("%.3g",first)+unit; ...
    "• Best: "+compose("%.3g",best)+unit+" at "+steps(x(at))],newline);
end

function text = steps(value)
if value>=1e3, text = compose("%.0fk steps",value/1e3); else, text = compose("%d steps",round(value)); end
end

function value = onOff(condition)
if condition, value = 'on'; else, value = 'off'; end
end

function graphTools(ax)
% Pan/zoom that works both before and after a replay switches the figure to legacy exploration modes.
axtoolbar(ax,{'datacursor','pan','zoomin','zoomout','restoreview'});
ax.Toolbar.Visible = 'on';
ax.Interactions = [panInteraction zoomInteraction dataTipInteraction];
end

function emptyAxes(ax,heading,message)
cla(ax); view(ax,2); title(ax,heading); xlabel(ax,''); ylabel(ax,''); zlabel(ax,''); ax.XTick = []; ax.YTick = [];
xlim(ax,[0 1]); ylim(ax,[0 1]);
text(ax,0.5,0.5,message,'HorizontalAlignment','center','Units','normalized');
end

function text = valueText(value)
% Plain words and numbers; never JSON in the app.
if ischar(value) || (isstring(value) && isscalar(value)), text = string(value);
elseif isstruct(value) && isscalar(value)
    [p,t] = leaves(value,""); text = strjoin(humanKey(p)+" "+t,", ");
else, [~,text] = leaves(value,""); text = strjoin(text,", ");
end
end

function text = humanKey(path)
% "actor.LearnRate" -> "actor learn rate"
text = lower(regexprep(replace(string(path),"."," "),'([a-z0-9])([A-Z])','$1 $2'));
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
text = strjoin(compose("%.6g",double(value)),", ");
if numel(value)>1, text = "["+text+"]"; end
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
elseif ischar(value) || (isstring(value) && isscalar(value))
    paths = prefix; texts = string(value);
elseif islogical(value) && isscalar(value)
    paths = prefix; texts = string(value);
elseif isempty(value)
    paths = prefix; texts = "-";
else
    paths = prefix; texts = string(jsonencode(value));
end
end

function grid = panelGrid(parent,titleText,color,row,column)
panel = uipanel(parent,'Title',titleText,'BackgroundColor',color,'FontWeight','bold');
panel.Layout.Row = row; panel.Layout.Column = column;
grid = uigridlayout(panel,[1 1]); grid.BackgroundColor = color; grid.Padding = 8; grid.RowSpacing = 8; grid.ColumnSpacing = 8;
end
