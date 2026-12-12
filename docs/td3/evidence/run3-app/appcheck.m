W = "D:/University/Selected Topics in Robotics and AI MCT464/Reinforcement Learning Project/panda-waypoint-rl";
cd(W); startup; addpath(fullfile(W,'scripts','td3','gui')); root = string(pwd);
fprintf("APPCHECK %s\n",string(datetime("now")));
files = [dir('scripts/td3/gui/*.m'); dir('scripts/td3/td3_replay.m'); dir('scripts/td3/td3_launch.m'); dir('src/td3/td3StartMatlab.m')];
for k = 1:numel(files)
    p = fullfile(files(k).folder,files(k).name); issues = checkcode(p,'-id');
    fprintf("checkcode %-28s %d\n",files(k).name,numel(issues)); for i = 1:numel(issues), disp(issues(i).message), end
    assert(isempty(issues),'Static diagnostics in %s',p);
end
td3_gui_selfcheck(root,true);
R3 = "td3-dev-20261212-100303-651"; src3 = fullfile(root,"output",R3);
idx = readtable(fullfile(src3,'traces','index.csv'),TextType="string");
td3_replay_selfcheck(src3,idx.Episode(end));
ev = fullfile(root,"output","td3-eval-20261212-144122-614"); rows = readtable(fullfile(ev,'episodes.csv'),TextType="string");
td3_replay_selfcheck(ev,string(rows.CaseId(1)));
snap = td3DataAdapter("snapshot",root); assert(any(strcmp({snap.runs.id},R3))); disp(snap.capabilities); disp(snap.locks)
d = td3DataAdapter("detail",root,R3); assert(~isempty(d.episodes) && ~isempty(d.replays)); fprintf("run3 state %s, %d episodes, %d replays, %d checkpoints\n",string(d.state),height(d.episodes),numel(d.replays),numel(d.checkpoints)); disp(d.evaluations)
assert(any(d.evaluations.Evaluation=="td3-eval-20261212-144122-614"))
p = td3DataAdapter("preset",root,"p3-td3-300k-v2-lr3e-4-actorl2-0"); saved = td3_run_spec(src3);
s = td3DataAdapter("spec",root,p);
assert(isequal(s.overrides,saved.overrides) && isequal(s.rewardOverrides,saved.rewardOverrides) && s.budget==saved.budget && strlength(string(s.resumeFrom))==0)
disp("PRESET_RUN3_PASS")
c = td3DataAdapter("continuation",root,R3,"ckpt-0160083"); cs = td3DataAdapter("spec",root,c);
pf = td3_preflight(cs); disp(pf); assert(all(pf.Status~="fail")); disp("CONTINUATION_PREFLIGHT_PASS")
baseF = numel(findall(groot,'Type','figure')); baseT = numel(timerfindall);
app = td3_workstation; ui = app.UserData; assert(numel(ui.tabs.Children)==6)
for t = ui.tabs.Children', ui.tabs.SelectedTab = t; drawnow; fprintf("tab open: %s\n",t.Title); end
assert(any(strcmp(ui.runChoice.ItemsData,R3)))
ui.presetChoice.Value = 'p3-td3-300k-v2-lr3e-4-actorl2-0'; ui.loadPreset();
assert(any(strcmp(ui.settings.Data(:,2),'p3-td3-300k-v2-lr3e-4-actorl2-0')))
ui.runChoice.Value = R3; ui.runChoice.ValueChangedFcn(ui.runChoice,[]);
ui.tabs.SelectedTab = findobj(ui.tabs,'Title','Observe');
ui.replayButton.ButtonPushedFcn(ui.replayButton,[]); assert(strcmp(ui.scrub.Enable,'on'))
stepB = findobj(app,'Text','Step'); stepB.ButtonPushedFcn(stepB,[]); assert(ui.scrub.Value==1)
ui.scrub.Value = 50; ui.scrub.ValueChangedFcn(ui.scrub,[]); backB = findobj(app,'Text','Back'); backB.ButtonPushedFcn(backB,[]); assert(ui.scrub.Value==49)
ui.scrub.Value = ui.scrub.Limits(2); ui.scrub.ValueChangedFcn(ui.scrub,[]); stepB.ButtonPushedFcn(stepB,[]); assert(ui.scrub.Value==ui.scrub.Limits(2))
disp("STEP_BACK_PASS")
ui.playButton.ButtonPushedFcn(ui.playButton,[]); pause(0.5); ui.playButton.ButtonPushedFcn(ui.playButton,[]); assert(strcmp(ui.playback.Running,'off')); fprintf("play/pause stopped at step %d\n",ui.scrub.Value)
evalB = findobj(app,'Text','Evaluate development cases'); fprintf("Evaluate button: %s | %s\n",evalB.Enable,evalB.Tooltip)
ui.tabs.SelectedTab = findobj(ui.tabs,'Title','Evaluate & Export'); drawnow
fprintf("status: %s\n",string(ui.status.Text))
ui.playButton.ButtonPushedFcn(ui.playButton,[]); pause(0.2);   % close while playing
pollT = ui.timer; playT = ui.playback; close(app);
assert(~isvalid(pollT) && ~isvalid(playT))
fprintf("FIGURES baseline=%d remaining=%d; TIMERS baseline=%d remaining=%d\n",baseF,numel(findall(groot,'Type','figure')),baseT,numel(timerfindall))
assert(numel(findall(groot,'Type','figure'))==baseF && numel(timerfindall)==baseT)
disp("APPCHECK_PASS")
