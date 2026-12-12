function fig = td3_workstation(root,visible)
% One-window TD3 operator workstation. Training is never run on the UI thread.
arguments
    root (1,1) string = string(fileparts(fileparts(fileparts(fileparts(mfilename('fullpath'))))))
    visible (1,1) string {mustBeMember(visible,["on","off"])} = "on"
end
cards = jsondecode(fileread(fullfile(root,'docs','td3','cards.json')));
draft = td3DataAdapter("preset",root,"baseline-defaults");
snapshot = td3DataAdapter("snapshot",root);
detail = td3DataAdapter("detail",root,"");
settingRows = []; diagnosticRows = []; polling = false;
replay = []; replayIndex = 0; replayKey = ""; playback = [];
fig = uifigure('Name','MCT464 | TD3 workstation','Position',[80 60 1280 860], ...
    'Visible',visible,'CloseRequestFcn',@closeApp);
main = uigridlayout(fig,[4 1]);
main.RowHeight = {44,48,'1x',42}; main.Padding = [14 10 14 10];
header = uigridlayout(main,[1 6]);
header.ColumnWidth = {48,'1x',90,130,130,100}; header.Padding = [0 0 0 0];
uilabel(header,'Text','Run','FontWeight','bold');
runChoice = uidropdown(header,'Items',{'No run yet'},'ItemsData',{''}, ...
    'ValueChangedFcn',@refresh);
uibutton(header,'Text','Refresh','ButtonPushedFcn',@refresh);
uilabel(header,'Text','Settings detail');
level = uidropdown(header,'Items',{'Basic','Advanced'},'ValueChangedFcn',@showSettings);
uilabel(header,'Text','TD3 only','FontWeight','bold');
status = uilabel(main,'Text','[i] No run yet','WordWrap','on');
tabs = uitabgroup(main);
configure = uitab(tabs,'Title','Configure');
trainTab = uitab(tabs,'Title','Train');
observe = uitab(tabs,'Title','Observe');
diagnose = uitab(tabs,'Title','Diagnose');
compare = uitab(tabs,'Title','Compare & Tune');
evaluate = uitab(tabs,'Title','Evaluate & Export');
footer = uilabel(main,'Text','[i] Draft changes do not alter an active run. Final seed 301 remains sealed.', ...
    'WordWrap','on');

% Configure: the selected row's full help is always readable beside its value.
cg = uigridlayout(configure,[6 2]);
cg.RowHeight = {38,50,'1x',150,40,78}; cg.ColumnWidth = {'3x','2x'};
presets = uigridlayout(cg,[1 3]); presets.Layout.Column = [1 2];
presets.ColumnWidth = {110,'1x',150}; presets.Padding = [0 0 0 0];
uilabel(presets,'Text','Draft preset');
presetChoice = uidropdown(presets,'Items',{'baseline-defaults','dev-tuned-v1','dev-tuned-v2-reward', ...
    'p3-td3-300k-v2-lr3e-4-actorl2-0'});
uibutton(presets,'Text','Load preset into draft','ButtonPushedFcn',@loadPreset);
note = uilabel(cg,'Text','[i] Loading a preset only changes the draft. Select a setting for meaning, reason and range.', ...
    'WordWrap','on'); note.Layout.Column = [1 2];
settingsTable = uitable(cg,'ColumnName',{'Setting','Draft / override','Inspected value','Units','Inspected source'}, ...
    'ColumnEditable',[false true false false false],'RowName',{}, ...
    'CellSelectionCallback',@settingHelp,'CellEditCallback',@editSetting);
settingsHelp = uitextarea(cg,'Editable','off');
configText = uitextarea(cg,'Editable','off'); configText.Layout.Column = [1 2];
validateButton = uibutton(cg,'Text','Check draft + preflight','ButtonPushedFcn',@validateDraft);
validateButton.Tooltip = 'Checks local input ranges. Backend preflight is also required before Start.';
startButton = uibutton(cg,'Text','Start development / smoke','Enable','off','ButtonPushedFcn',@startRun);
locked = uilabel(cg,'Text','[!] Shared task/reward and cfg.approved are read-only. Assessed training, final evaluation and submission require Ahmed and review.', ...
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

og = uigridlayout(observe,[5 2]); og.RowHeight = {52,34,'2x',44,'1x'};
observationNote = uilabel(og,'Text','[i] Saved traces only. Playback does not pause learning.', ...
    'WordWrap','on'); observationNote.Layout.Column = [1 2];
replayChoice = uidropdown(og,'Items',{'No saved trace yet'},'ItemsData',0,'Enable','off');
replayButton = uibutton(og,'Text','Load saved trace','Enable','off','ButtonPushedFcn',@replayRun);
replayAxes = uiaxes(og); emptyAxes(replayAxes,'Saved Panda replay','No saved trace yet');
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
checkpointPanel = uigridlayout(og,[2 1]); checkpointPanel.RowHeight = {30,'1x'};
checkpointChoice = uidropdown(checkpointPanel,'Items',{'No checkpoint yet'},'ItemsData',{''},'Enable','off');
uitextarea(checkpointPanel,'Editable','off','Value',checkpointLines());

dg = uigridlayout(diagnose,[4 2]); dg.RowHeight = {48,34,'1x',170}; dg.ColumnWidth = {'1x','2x'};
diagnosticNote = uilabel(dg,'Text',string(cards.notice),'WordWrap','on'); diagnosticNote.Layout.Column = [1 2];
searchBox = uieditfield(dg,'text','Placeholder','Search symptoms or evidence', ...
    'ValueChangingFcn',@(s,e) filterCards(string(e.Value)),'ValueChangedFcn',@(s,e) filterCards(string(s.Value)));
searchBox.Layout.Column = [1 2];
symptoms = uilistbox(dg,'ValueChangedFcn',@showDiagnostic);
diagnosticText = uitextarea(dg,'Editable','off');
rulesText = uitextarea(dg,'Editable','off','Value',ruleLines()); rulesText.Layout.Column = [1 2];

pg = uigridlayout(compare,[5 2]); pg.RowHeight = {56,34,'1x',40,105};
compareNote = uilabel(pg,'Text','[i] Compare fixed development cases with matching shared config and budget. Training return alone does not select a policy.', ...
    'WordWrap','on'); compareNote.Layout.Column = [1 2];
compareA = uidropdown(pg,'Items',{'No run yet'},'ItemsData',{''},'ValueChangedFcn',@showComparison);
compareB = uidropdown(pg,'Items',{'No run yet'},'ItemsData',{''},'ValueChangedFcn',@showComparison);
comparisonText = uitextarea(pg,'Editable','off'); comparisonText.Layout.Column = [1 2];
cloneButton = uibutton(pg,'Text','Copy full spec to fresh draft','Enable','off','ButtonPushedFcn',@cloneDraft);
uilabel(pg,'Text','[i] Clone creates a new in-memory draft; it never resumes automatically.','WordWrap','on');
decisionText = uitextarea(pg,'Editable','off','Value', ...
    {'One-change review: record symptom, evidence, hypothesis, proposed change and expected metric.', ...
    'Use fresh matched seeds/budgets; label checkpoint reuse as warm-start unless exact continuation is verified.', ...
    'A persisted decision log awaits backend support.'}); decisionText.Layout.Column = [1 2];

eg = uigridlayout(evaluate,[5 2]); eg.RowHeight = {65,44,44,'1x',70};
evaluationNote = uilabel(eg,'Text','[i] Development evaluation uses a frozen greedy policy: no learning or exploration. Final assessment (seed 301) stays locked.', ...
    'WordWrap','on'); evaluationNote.Layout.Column = [1 2];
evalButton = uibutton(eg,'Text','Evaluate development cases','Enable','off','ButtonPushedFcn',@evaluateRun);
exportButton = uibutton(eg,'Text','Export recorded evidence','Enable','off','ButtonPushedFcn',@exportRun);
uilabel(eg,'Text','Final assessment: locked','FontWeight','bold');
uilabel(eg,'Text','Ahmed approval and Nyx review required.','WordWrap','on');
evaluationTable = uitable(eg,'ColumnName',{'Evidence','Availability'},'RowName',{}); evaluationTable.Layout.Column = [1 2];
evaluationFooter = uilabel(eg,'Text','No evaluation yet. Exports must include real case IDs, source/config provenance, failures and units.', ...
    'WordWrap','on'); evaluationFooter.Layout.Column = [1 2];

showSettings(); showPhase(); filterCards(""); refresh();
playback = timer('ExecutionMode','fixedSpacing','Period',0.05,'BusyMode','drop', ...
    'TimerFcn',@playTick,'ErrorFcn',@(s,e) pauseReplay());
poller = timer('ExecutionMode','fixedSpacing','Period',5,'BusyMode','drop', ...
    'TimerFcn',@refresh,'ErrorFcn',@(s,e) pollError());
fig.UserData = struct('root',root,'timer',poller,'tabs',tabs,'settings',settingsTable, ...
    'search',searchBox,'symptoms',symptoms,'status',status,'runChoice',runChoice, ...
    'level',level,'startButton',startButton,'stopButton',stopButton, ...
    'presetChoice',presetChoice,'loadPreset',@loadPreset,'playback',playback,'replayChoice',replayChoice, ...
    'replayButton',replayButton,'scrub',scrub,'playButton',playButton);
start(poller);

    function refresh(varargin)
        if polling || ~isvalid(fig), return; end
        polling = true; finish = onCleanup(@() endPoll());
        try
            snapshot = td3DataAdapter("snapshot",root);
            updateRunList(runChoice); updateRunList(compareA); updateRunList(compareB);
            previousConfig = detail.config;
            detail = td3DataAdapter("detail",root,string(runChoice.Value));
            if ~isequaln(previousConfig,detail.config), showSettings(); end
            note.Text = "[i] "+detail.configSource+". Draft overrides are shown separately.";
            if ~isempty(fieldnames(draft.rewardOverrides))
                note.Text = note.Text+" [!] Draft uses a TD3-only reward variant; returns differ from the shared SAC scale.";
            end
            status.Text = "[i] " + string(detail.state) + " | " + string(snapshot.reason);
            trainMessage.Text = "[i] " + string(detail.reason);
            metrics.Data = detail.summary;
            configText.Value = configLines();
            setCapability(startButton,'start'); setCapability(stopButton,'stop');
            setCapability(resumeButton,'resume');
            setCapability(evalButton,'evaluate'); setCapability(exportButton,'export');
            if isempty(detail.checkpoints)
                checkpointChoice.Items = {'No checkpoint yet'}; checkpointChoice.ItemsData = {''};
                checkpointChoice.Enable = 'off';
            else
                old = string(checkpointChoice.Value); checkpointChoice.Items = cellstr(detail.checkpoints);
                checkpointChoice.ItemsData = cellstr(detail.checkpoints); checkpointChoice.Enable = 'on';
                if ismember(old,detail.checkpoints), checkpointChoice.Value = char(old); end
            end
            resumeButton.Enable = onOff(snapshot.capabilities.resume && ~isempty(detail.checkpoints));
            resumeButton.Tooltip = 'Prepares the complete saved spec and checkpoint path for review; Start still runs preflight. No exact continuation claim.';
            if isempty(detail.checkpoints), resumeButton.Tooltip = 'No backend-verified checkpoint is available for the selected run.'; end
            cloneButton.Enable = onOff(~isempty(fieldnames(detail.spec)));
            cloneButton.Tooltip = 'Copies the complete saved spec, including overrides/reward/note, and clears resumeFrom.';
            if isempty(fieldnames(detail.spec)), cloneButton.Tooltip = 'Select a run with a readable complete saved spec.'; end
            updateReplayList();
            setTelemetry(learningTable,detail.learning,'No learner rows yet. NaN means no update, never zero loss.');
            setTelemetry(eventsTable,detail.events,'No recorded events yet.');
            setTelemetry(episodesTable,detail.episodes,'No recorded episodes yet.');
            if isempty(detail.episodes)
                emptyAxes(returnAxes,'Episode return','No recorded episodes yet');
            else
                % Adapter supplies only complete, schema-checked telemetry rows.
                plot(returnAxes,detail.episodes.GlobalStep,detail.episodes.Return,'LineWidth',1.3);
                returnAxes.XTickMode = 'auto'; returnAxes.YTickMode = 'auto';
                returnAxes.XLimMode = 'auto'; returnAxes.YLimMode = 'auto';
                returnAxes.Visible = 'on'; xlabel(returnAxes,'Environment steps'); ylabel(returnAxes,'Episode return (reward sum)');
            end
            if isempty(detail.evaluations)
                evaluationTable.Data = {'Development evaluation','No evaluation yet'};
            else
                evaluationTable.Data = detail.evaluations;
                evaluationTable.ColumnName = detail.evaluations.Properties.VariableNames;
            end
            showComparison();
        catch err
            status.Text = "[!] Refresh failed: " + string(err.message);
            for button = [startButton stopButton resumeButton replayButton evalButton exportButton]
                button.Enable = 'off'; button.Tooltip = char(status.Text);
            end
        end
    end

    function endPoll()
        polling = false;
    end

    function updateRunList(control)
        old = string(control.Value);
        ids = string({snapshot.runs.id});
        control.Items = cellstr(["No run selected" ids]); control.ItemsData = cellstr(["" ids]);
        control.Enable = 'on';
        if ismember(old,["" ids]), control.Value = char(old); else, control.Value = ''; end
    end

    function setCapability(button,capability)
        available = snapshot.capabilities.(capability);
        if ~strcmp(capability,'start'), available = available && strlength(string(runChoice.Value)) > 0; end
        if strcmp(capability,'stop'), available = available && ismember(detail.state,["starting","running","stopping"]); end
        button.Enable = onOff(available);
        switch capability
            case 'start'
                button.Tooltip = 'Explicit confirmation and backend preflight are required; td3_launch starts a background worker.';
                if ~available, button.Tooltip = 'Backend contract or td3RunSpec / td3_preflight / td3_launch is unavailable.'; end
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
        data = cell(numel(settingRows),5);
        for row = 1:numel(settingRows)
            setting = cards.settings(settingRows(row));
            proposed = draftValue(string(setting.id)); actual = "Unavailable";
            if isfield(detail.config,setting.id), actual = valueText(detail.config.(setting.id)); end
            data(row,:) = {setting.label,char(proposed),char(actual),setting.units,char(detail.configSource)};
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
                draft = candidate; footer.Text = "[i] Draft updated. Selected run is unchanged. Check the diff before Start.";
            else
                footer.Text = "[!] " + strjoin(problems," ");
            end
        end
        showSettings(); configText.Value = configLines();
    end

    function lines = configLines()
        lines = ["Draft proposals (explicit Start confirmation required):"; string(jsonencode(draft,PrettyPrint=true)); ...
            detail.configSource+":"; string(jsonencode(detail.config,PrettyPrint=true))];
        lines = splitlines(strjoin(lines,newline));
    end

    function loadPreset(varargin)
        try
            draft = td3DataAdapter("preset",root,string(presetChoice.Value));
            showSettings(); configText.Value = configLines(); refresh();
            footer.Text = "[i] Loaded recorded preset into draft only. Review overrides, reward weights and saved approval note before Start.";
        catch err
            footer.Text = "[!] "+string(err.message);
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
            configText.Value = [configLines(); "Backend preflight:"; string(checks.Check)+" | "+string(checks.Status)+" | "+string(checks.Detail)];
            footer.Text = "[i] Preflight finished. Review pass/warn/fail details. No run was launched.";
        catch err
            footer.Text = "[!] "+string(err.message);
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
            symptoms.Enable = 'off'; diagnosticText.Value = {'No matching card. Try movement, dwell, reward, runtime or collision.'};
        else
            symptoms.Items = cellstr(string({cards.diagnostics(diagnosticRows).title}));
            symptoms.ItemsData = diagnosticRows; symptoms.Value = diagnosticRows(1); symptoms.Enable = 'on'; showDiagnostic();
        end
    end

    function showDiagnostic(varargin)
        if symptoms.Value == 0, return; end
        card = cards.diagnostics(symptoms.Value);
        diagnosticText.Value = {['[?] ' card.title]; ''; ['Inspect: ' card.inspect]; ''; ...
            ['Decide & act: ' card.decision]; ''; ['Verify: ' card.verify]; ''; ...
            ['Relevant plots / metrics: ' card.metrics]; ''; ...
            ['Selected run: ' char(runChoice.Value)]; ...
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

    function showComparison(varargin)
        if isempty(compareA.Value) || isempty(compareB.Value)
            comparisonText.Value = {'No runs to compare yet.'}; return;
        end
        a = td3DataAdapter("detail",root,string(compareA.Value));
        b = td3DataAdapter("detail",root,string(compareB.Value));
        lines = ["A: "+string(compareA.Value); "B: "+string(compareB.Value)];
        if strcmp(compareA.Value,compareB.Value), lines(end+1) = "[i] Select two different runs for a comparison."; end
        fields = union(fieldnames(a.config),fieldnames(b.config)); differences = 0;
        for index = 1:numel(fields)
            key = fields{index}; av = "<absent>"; bv = av;
            if isfield(a.config,key), av = string(jsonencode(a.config.(key))); end
            if isfield(b.config,key), bv = string(jsonencode(b.config.(key))); end
            if av ~= bv
                lines(end+1) = string(key)+": "+av+" -> "+bv; differences = differences+1; %#ok<AGROW>
            end
        end
        if differences == 0, lines(end+1) = "No recorded configuration differences."; end
        lines(end+1) = "[!] Comparable case IDs, shared/source fingerprints and budgets must be verified before interpreting outcomes.";
        lines = [lines; ""; "Recorded A status / metrics:"; string(a.summary(:,1))+": "+string(a.summary(:,2)); ...
            ""; "Recorded B status / metrics:"; string(b.summary(:,1))+": "+string(b.summary(:,2))];
        comparisonText.Value = lines;
    end

    function cloneDraft(varargin)
        draft = detail.spec; draft.resumeFrom = '';
        name = char(draft.name); draft.name = [name(1:min(numel(name),40)) '-variant'];
        showSettings(); configText.Value = configLines(); tabs.SelectedTab = configure;
        footer.Text = "[i] Full saved spec copied to fresh draft. Saved overrides and approval note are visible for review.";
    end

    function startRun(varargin)
        if ~isempty(td3ValidateDraft(draft)), validateDraft(); return; end
        fresh = td3DataAdapter("snapshot",root);
        lines = ["Name: "+string(draft.name)+" | mode: "+string(draft.mode); ...
            "Budget: "+draft.budget+" environment steps | checkpoint every "+draft.checkpointEvery+" steps"; ...
            "Trace every "+draft.traceEvery+" episodes | monitor: "+valueText(draft.monitor); ...
            "TD3 option overrides: "+valueText(draft.overrides); ...
            "TD3 reward overrides: "+valueText(draft.rewardOverrides); ...
            "Checkpoint source: "+string(draft.resumeFrom); ...
            "Recorded approval note: "+string(draft.approvalNote); ...
            "Start checks preflight, then launches a background MATLAB worker."];
        if ~isempty(fieldnames(draft.rewardOverrides))
            lines(end+1) = "[!] TD3 reward variant: returns differ from the shared SAC reward scale.";
        end
        if ~isempty(fresh.locks)
            lines = ["[!] Another run holds run.lock. Starting an additional worker can compete for resources:"; fresh.locks; ""; lines];
        end
        choice = uiconfirm(fig,strjoin(lines,newline),'Review proposed development configuration', ...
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
            footer.Text = '[i] Continuation draft prepared. MATLAB train() counters may restart; preflight must pass before an explicit Start.';
        catch err
            footer.Text = "[!] "+string(err.message);
        end
    end
    function updateReplayList()
        old = replayChoice.Value;
        if isempty(detail.replays)
            replayChoice.Items = {'No saved trace yet'}; replayChoice.ItemsData = 0;
            replayChoice.Enable = 'off'; replayButton.Enable = 'off';
            replayButton.Tooltip = 'No saved training/evaluation trace is available.';
        else
            replayChoice.Items = {detail.replays.label}; replayChoice.ItemsData = 1:numel(detail.replays);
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
            replay = td3DataAdapter("replay",root,item,replayAxes);
            replayKey = string(runChoice.Value); replayIndex = 0;
            scrub.Limits = [0 max(1,replay.n)]; playback.Period = replay.dt;
            for control = [playButton resetButton backButton stepButton], control.Enable = 'on'; end
            scrub.Enable = 'on'; traceMetric.Enable = 'on';
            observationNote.Text = "[i] "+replay.label+" | "+replay.caseId+". Playback never pauses training.";
            seek(0);
        catch err
            releaseReplay(); footer.Text = "[!] "+string(err.message);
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
        frame = replay.frame(index);
        frameText.Value = {char(replay.label); char("Case: "+replay.caseId); ...
            char(compose('Step %d/%d | simulated time %.2f s',index,replay.n,frame.time)); ...
            char(compose('Pose target W%d | distance %.5f m | dwell %d intervals',frame.active,frame.distance,frame.dwell)); ...
            char("Reward target: "+valueText(frame.rewardTarget)+" | recorded error (m): "+valueText(frame.recordedErrorM)); ...
            char("Applied increments (rad): "+valueText(frame.increment)); ...
            char("Reward: "+frame.reward+" | outcome: "+frame.outcome+" | reason: "+frame.reason); ...
            'Requested training actions already include MATLAB clipping; pre-clip exploration noise is unavailable.'};
        plotTrace();
    end
    function plotTrace(varargin)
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
        plot(traceAxes,t.Step,values); xlabel(traceAxes,'Episode step'); ylabel(traceAxes,metric);
        title(traceAxes,'Recorded trace');
        if size(values,2)==7, legend(traceAxes,cellstr(compose("Joint %d",1:7)),'Location','best');
        else, legend(traceAxes,'off'); end
        xline(traceAxes,replayIndex,':','Playback');
    end
    function togglePlay(varargin)
        if isempty(replay), return; end
        if strcmp(playback.Running,'on'), pauseReplay(); return; end
        if replayIndex>=replay.n, renderReplay(0); end
        playButton.Text = 'Pause'; start(playback);
    end
    function playTick(varargin)
        if isempty(replay) || replayIndex>=replay.n, pauseReplay(); return; end
        try
            renderReplay(replayIndex+1);
        catch err
            pauseReplay(); footer.Text = "[!] Playback: "+string(err.message);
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
    end
    function evaluateRun(varargin)
        source = string(checkpointChoice.Value); if source=="", source = "policy.mat"; end
        choice = uiconfirm(fig,"Evaluate "+string(runChoice.Value)+" / "+source+ ...
            " on the 10 seed-201 tuning cases in a background MATLAB? No learning, no exploration; seed 301 is not used.", ...
            'Start development evaluation','Options',{'Evaluate','Cancel'},'DefaultOption',2,'CancelOption',2);
        if strcmp(choice,'Evaluate'), perform("evaluate",string(runChoice.Value),string(checkpointChoice.Value)); end
    end
    function exportRun(varargin)
        perform("export",string(runChoice.Value));
    end
    function perform(action,varargin)
        try
            message = td3DataAdapter(action,root,varargin{:});
            footer.Text = "[i] " + string(message); refresh();
        catch err
            footer.Text = "[!] " + string(err.message);
        end
    end
    function pollError()
        if isvalid(fig), status.Text = '[!] Status refresh stopped. Use Refresh to retry.'; end
    end
    function closeApp(varargin)
        if exist('poller','var') && isvalid(poller), stop(poller); delete(poller); end
        releaseReplay();
        if ~isempty(playback) && isvalid(playback), delete(playback); end
        delete(fig); % Closing the viewer never claims to stop a training worker.
    end
end

function value = onOff(condition)
if condition, value = 'on'; else, value = 'off'; end
end

function emptyAxes(ax,heading,message)
cla(ax); title(ax,heading); ax.XTick = []; ax.YTick = [];
xlim(ax,[0 1]); ylim(ax,[0 1]);
text(ax,0.5,0.5,message,'HorizontalAlignment','center','Units','normalized');
end

function text = valueText(value)
if ischar(value) || (isstring(value) && isscalar(value)), text = string(value);
else, text = string(jsonencode(value)); end
end

function setTelemetry(control,rows,message)
if isempty(rows)
    control.ColumnName = {'Availability'}; control.Data = {message};
else
    control.ColumnName = rows.Properties.VariableNames; control.Data = rows;
end
end
