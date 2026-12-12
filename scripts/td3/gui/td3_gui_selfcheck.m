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
    assert(numel(ui.tabs.Children) == 6);
    assert(strcmp(ui.level.Value,'Basic'));
    countBasic = size(ui.settings.Data,1);
    ui.level.Value = 'Advanced'; ui.level.ValueChangedFcn(ui.level,[]);
    assert(size(ui.settings.Data,1) > countBasic);
    ui.search.Value = 'dwell'; ui.search.ValueChangedFcn(ui.search,[]);
    assert(numel(ui.symptoms.Items) < 10 && strcmp(ui.symptoms.Enable,'on'));
    ui.search.Value = 'no-such-symptom-xyz'; ui.search.ValueChangedFcn(ui.search,[]);
    assert(strcmp(ui.symptoms.Enable,'off'));
    ui.search.Value = ''; ui.search.ValueChangedFcn(ui.search,[]);
    assert(numel(ui.symptoms.Items) == 10);
    ui.presetChoice.Value = 'baseline-defaults'; ui.loadPreset();
    assert(any(strcmp(ui.settings.Data(:,2),'baseline-defaults')));
    % Read-only real-data integration. No Start/Stop/preflight callbacks are invoked.
    for k = 1:numel(snapshot.runs)
        data = td3DataAdapter("detail",root,string(snapshot.runs(k).id));
        if isempty(data.replays), continue; end
        ui.runChoice.Value = snapshot.runs(k).id; ui.runChoice.ValueChangedFcn(ui.runChoice,[]);
        assert(strcmp(ui.replayButton.Enable,'on'));
        countFigures = numel(findall(groot,'Type','figure'));
        ui.replayButton.ButtonPushedFcn(ui.replayButton,[]);
        assert(strcmp(ui.scrub.Enable,'on')); % A load error leaves controls disabled.
        assert(numel(findall(groot,'Type','figure'))==countFigures);
        ui.scrub.Value = min(2,ui.scrub.Limits(2)); ui.scrub.ValueChangedFcn(ui.scrub,[]);
        ui.runChoice.Value = ''; ui.runChoice.ValueChangedFcn(ui.runChoice,[]);
        assert(strcmp(ui.scrub.Enable,'off'));
        break
    end
    timerHandle = ui.timer; playbackHandle = ui.playback;
    close(f); assert(~isvalid(timerHandle) && ~isvalid(playbackHandle));
end
disp('TD3_GUI_SELFCHECK_PASS (no training)');
end

function closeIfValid(f)
if isvalid(f), close(f); end
end
