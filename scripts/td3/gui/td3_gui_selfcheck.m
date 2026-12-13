function td3_gui_selfcheck(root,openWindow)
% Nontraining checks. Does not call backend training/evaluation or use seed 301.
arguments
    root (1,1) string = string(fileparts(fileparts(fileparts(fileparts(mfilename('fullpath'))))))
    openWindow (1,1) logical = true
end
cards = jsondecode(fileread(fullfile(root,'docs','td3','cards.json')));
assert(cards.schemaVersion == 1);
assert(numel(cards.diagnostics) == 10 && numel(cards.phases) == 6 && numel(cards.rules) == 3);
ids = string({cards.settings.id}); assert(numel(unique(ids)) == numel(ids));
for card = cards.diagnostics.'
    assert(all(strlength(string({card.inspect,card.decision,card.verify,card.metrics})) > 0));
end
for setting = cards.settings.'
    assert(all(strlength(string({setting.label,setting.units,setting.meaning,setting.why,setting.validRange})) > 0));
end
unavailable = strings(0,1); % every setting opens its real source line, or says why it cannot
for id = ids
    try
        [~,line,code] = td3SettingSource(root,id); assert(line>=1 && ~isempty(code));
    catch err
        assert(err.identifier=="td3:SourceUnavailable"); unavailable(end+1) = id; %#ok<AGROW>
    end
end
assert(isequal(unavailable,"evaluateEvery"),'Unmapped settings: %s',strjoin(unavailable,', '));
% Reward cards show run-local values (300k run: 50 / 10 from rewardOverrides, shared defaults 20 / 4):
% their source must be the TD3 override, labelled as such, not the shared default line.
run = jsondecode(fileread(fullfile(root,'output','td3-dev-20261213-035345-755','run.json')));
assert(run.rewardOverrides.progressPerMetre==50 && run.rewardOverrides.waypoint==10);
for id = ["rewardProgress","rewardWaypoint"]
    [file,line,code,note] = td3SettingSource(root,id);
    lines = splitlines(string(fileread(file)));
    assert(endsWith(file,"td3_train.m") && contains(lines(line),"spec.rewardOverrides.(key)") && any(contains(code,"rewardOverrides")));
    assert(contains(note,"rewardOverrides") && contains(note,"shared defaults"),'%s source must say it is the TD3 override.',id);
end
draft = td3DataAdapter("preset",root,"baseline-defaults");
assert(strcmp(draft.name,'baseline-defaults') && islogical(draft.monitor) && ~draft.monitor);
assert(isempty(td3ValidateDraft(draft)));
bad = draft; bad.seed = 301; assert(~isempty(td3ValidateDraft(bad)));
bad = draft; bad.budget = NaN; assert(~isempty(td3ValidateDraft(bad)));
bad = draft; bad.budget = 1.5; assert(~isempty(td3ValidateDraft(bad)));
bad = draft; bad.seed = -1; assert(~isempty(td3ValidateDraft(bad)));
bad = draft; bad.mode = 'assessed'; assert(~isempty(td3ValidateDraft(bad)));
bad = draft; bad.monitor = 'none'; assert(~isempty(td3ValidateDraft(bad)));
bad = draft; bad.traceEvery = 0; assert(~isempty(td3ValidateDraft(bad)));
inspected = td3DataAdapter("detail",root,"");
evidence = fullfile(root,'docs','td3','evidence','gate0','td3-options.json');
if isfile(evidence)
    saved = jsondecode(fileread(evidence));
    assert(isequaln(inspected.config.actualAgentOptions,saved.options));
    assert(contains(inspected.configSource,'inspected 11 Dec'));
end
snapshot = td3DataAdapter("snapshot",root);
variantRun = "";
for k = 1:numel(snapshot.runs)
    try
        record = jsondecode(fileread(fullfile(snapshot.runs(k).folder,'run.json')));
    catch
        continue; % A new worker can create its folder before writing run.json.
    end
    if ~isfield(record,'variant'), continue; end
    data = td3DataAdapter("detail",root,string(snapshot.runs(k).id));
    if ~isfield(data.config,'variantRecord'), continue; end
    variantRun = string(snapshot.runs(k).id);
    spec = td3DataAdapter("spec",root,data.spec);
    assert(isequal(td3Variant(spec.variant),td3Variant(data.spec.variant)));
    assert(strcmp(data.variantText,data.config.variantRecord.summary));
    assert(isempty(td3DataAdapter("validate",root,data.spec)));
    bad = data.spec; bad.variant.unknown = true;
    assert(~isempty(td3DataAdapter("validate",root,bad)));
    if ~isempty(data.episodes)
        assert(strcmp(data.episodes.Properties.VariableNames{2},'StartWaypoint'));
    end
end
benchmark = td3DataAdapter("benchmark",root,"td3-dev-20261212-100303-651");
if isfile(fullfile(root,'output','td3-eval-20261212-144122-614','eval.json'))
    assert(any(contains(benchmark,'Same frozen 10 cases, config and shared source verified')));
else
    assert(any(contains(benchmark,'Baseline evidence unavailable')));
end
for name = ["dev-tuned-v1","dev-tuned-v2-reward"]
    for k = 1:numel(snapshot.runs)
        file = fullfile(snapshot.runs(k).folder,'run.json');
        if ~isfile(file), continue; end
        run = jsondecode(fileread(file));
        if string(run.name)~=name, continue; end
        preset = td3DataAdapter("preset",root,name);
        assert(isequal(preset.overrides,run.spec.overrides) && islogical(preset.monitor));
        if isfield(run.spec,'rewardOverrides'), assert(isequal(preset.rewardOverrides,run.spec.rewardOverrides)); end
        assert(isempty(preset.resumeFrom));
        spec = td3DataAdapter("spec",root,preset);
        assert(isequal(spec.overrides,preset.overrides));
        assert(isequal(spec.rewardOverrides,preset.rewardOverrides));
        assert(spec.monitor==preset.monitor && spec.traceEvery==preset.traceEvery);
        assert(strcmp(spec.approvalNote,preset.approvalNote));
        break
    end
end
missing = td3DataAdapter("snapshot",string(tempname));
assert(isempty(missing.runs));
assert(~any(cell2mat(struct2cell(missing.capabilities))));
if openWindow
    f = td3_workstation(root,"off"); cleanup = onCleanup(@() closeIfValid(f));
    ui = f.UserData;
    ui.showTests.Value = true; ui.showTests.ValueChangedFcn(ui.showTests,[]);
    % Basic app: five tabs, no Diagnose, no detail level, every setting listed, one text area (setting help).
    assert(numel(ui.tabs.Children) == 6 && isempty(findobj(ui.tabs,'Title','Diagnose')));
    assert(~isfield(ui,'level') && size(ui.settings.Data,1)==numel(cards.settings));
    assert(isscalar(findall(f,'Type','uitextarea')),'No code or JSON boxes in the app.');
    assert(isempty(findobj(f,'Text','Check settings')) && isempty(findobj(f,'Text','Prepare checkpoint continuation')));
    ui.presetChoice.Value = 'baseline-defaults'; ui.loadPreset();
    assert(any(strcmp(ui.settings.Data(:,2),'baseline-defaults')));
    if variantRun~=""
        ui.runChoice.Value = char(variantRun); ui.runChoice.ValueChangedFcn(ui.runChoice,[]);
        noiseRow = find(strcmp(ui.settings.Data(:,1),'Exploration noise scale'),1);
        assert(contains(string(ui.settings.Data{noiseRow,4}),'rad / agent x 0.01 rad'));
        selectTab(ui,'Train');
        assert(any(contains(string(ui.metrics.Data(:,2)),'input scale')),'Train shows the run variant.');
        assert(numel(splitlines(string(ui.highlights.Text)))<=3 && startsWith(string(ui.highlights.Text),"•"));
        selectTab(ui,'Evaluate & Export');
        assert(~strcmp(string(ui.status.Text),'Reload failed'));
    end
    for tab = ["Configure","Train","Observe","Waypoints","Compare & Tune","Evaluate & Export"]
        selectTab(ui,tab); labels = findall(f,'Type','uilabel');
        assert(~any(arrayfun(@(label) any(contains(string(label.Text),["[i]","[!]"])),labels)), ...
            '%s: no bracket status markers.',tab);
    end
    % Read-only real-data integration. No Start/Stop/preflight callbacks are invoked.
    for k = 1:numel(snapshot.runs)
        data = td3DataAdapter("detail",root,string(snapshot.runs(k).id));
        if isempty(data.replays), continue; end
        ui.runChoice.Value = snapshot.runs(k).id; ui.runChoice.ValueChangedFcn(ui.runChoice,[]);
        assert(strcmp(ui.replayButton.Enable,'on'));
        countFigures = numel(findall(groot,'Type','figure'));
        selectTab(ui,'Observe');
        ui.replayButton.ButtonPushedFcn(ui.replayButton,[]);
        assert(strcmp(ui.scrub.Enable,'on'),'%s: %s',string(snapshot.runs(k).id),strjoin(string(ui.footer.Text),' '));
        assert(numel(findall(groot,'Type','figure'))==countFigures);
        % One press loads: the button then reads Loaded and stays off until another trace is chosen.
        assert(strcmp(ui.replayButton.Text,'Loaded') && strcmp(ui.replayButton.Enable,'off'));
        assert(strcmp(ui.playButton.Enable,'on'));
        loaded = ui.replayChoice.Value; other = setdiff(ui.replayChoice.ItemsData,loaded);
        if ~isempty(other)
            ui.replayChoice.Value = other(1); ui.replayChoice.ValueChangedFcn(ui.replayChoice,[]);
            assert(strcmp(ui.replayButton.Text,'Load saved trace') && strcmp(ui.replayButton.Enable,'on'));
            ui.replayChoice.Value = loaded; ui.replayChoice.ValueChangedFcn(ui.replayChoice,[]);
            assert(strcmp(ui.replayButton.Text,'Loaded') && strcmp(ui.replayButton.Enable,'off'));
        end
        ui.scrub.Value = min(2,ui.scrub.Limits(2)); ui.scrub.ValueChangedFcn(ui.scrub,[]);
        ui.runChoice.Value = ''; ui.runChoice.ValueChangedFcn(ui.runChoice,[]);
        assert(strcmp(ui.scrub.Enable,'off'));
        break
    end
    playbackHandle = ui.playback;
    assert(~isfield(ui,'timer') && strcmp(playbackHandle.Running,'off'));
    close(f); assert(~isvalid(playbackHandle));
end
disp('TD3_GUI_SELFCHECK_PASS (no training)');
end

function closeIfValid(f)
if isvalid(f), close(f); end
end

function selectTab(ui,title)
ui.tabs.SelectedTab = findobj(ui.tabs,'Title',title);
ui.tabs.SelectionChangedFcn(ui.tabs,[]);
end
