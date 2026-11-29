function checkRandomRuns(validationFolder)
% Check a small seeded scenario batch and the real Randomize callback, hidden.
% New test outputs stay separate; the selected validation is never written.

%% 1. Require every terminal reason from a fixed five-scenario batch
if nargin<1
    root = fileparts(fileparts(mfilename("fullpath")));
    folders = dir(fullfile(root,"output","validation-*"));
    assert(~isempty(folders),"Run validation first, or pass its folder")
    validationFolder = fullfile(folders(end).folder,folders(end).name);
end
settings = load(fullfile(validationFolder,"cases.mat"),"cfg");
cfg = settings.cfg;
model = pandaModel(cfg);
before = snapshot(validationFolder);
% Seed 5 gives joint 1 in the joint-limit scenario (its drive seed is 7).
[folder,records] = random_runs(5,5,Show=false,Configuration=cfg);
runs = checkLog(folder,model,cfg);
assert(all(ismember(["success","timeout","joint_limit","self_collision"],runs.Termination)), ...
    "Fixed-seed batch did not cover all four real terminal outcomes")
assert(numel(unique(runs.Scenario))==5 && numel(records)==5)
assert(isfile(fullfile(folder,"metadata.json")) && isfile(fullfile(folder,"random-runs.mat")))

%% 2. Exercise the button twice: one new episode per press in the same session
visibility = get(groot,"DefaultFigureVisible");
set(groot,DefaultFigureVisible="off")
restore = onCleanup(@()set(groot,DefaultFigureVisible=visibility));
fig = animate_episode(validationFolder,cfg);
cleanup = onCleanup(@()closeIfOpen(fig));
assert(string(getappdata(fig,"ReplayRandomFolder"))=="", ...
    "Opening a replay must not create a random session")
assert(isequal(before,snapshot(validationFolder)),"Opening replay changed validation files")
setappdata(fig,"ReplayRandomSeed",5)
button = findobj(fig,Tag="ReplayRandomize");
count = getappdata(fig,"ReplayEpisodeCount");
ax = findobj(fig,Tag="ReplayAxes");
view(ax,[10 60])
session = "";
for press = 1:2
    button.Callback(button,[]);
    current = string(getappdata(fig,"ReplayRandomFolder"));
    if press==1
        session = current;
    end
    assert(current==session && current~=string(validationFolder) && current~=string(folder))
    logged = checkLog(session,model,cfg);
    assert(height(logged)==press && getappdata(fig,"ReplayEpisodeCount")==count+press, ...
        "Each press must append exactly one log row and one playable episode")
    files = dir(fullfile(session,"Run-*.csv"));
    assert(numel(files)==press,"Each press must write exactly one trace")
    assert(isequal(round(ax.View),[10 60]),"Randomize reset the camera")
    frame = getappdata(fig,"ReplayFrame");
    assert(frame.step==0 && frame.outcome=="running")
    slider = findobj(fig,Tag="ReplayStep");
    slider.Value = slider.Max; slider.Callback(slider,[]);
    frame = getappdata(fig,"ReplayFrame");
    trace = readtable(fullfile(session,logged.RunId(end)+".csv"));
    assert(frame.step==logged.Steps(end) && frame.outcome==logged.Termination(end) ...
        && frame.reward==trace.Reward(end),"The new episode cannot replay its terminal state")
    % Appending one at a time must match the same prefix of the five-run batch.
    expected = readtable(fullfile(folder,runs.RunId(press)+".csv"));
    assert(isequaln(trace,expected),"A repeated seed or appended batch changed its trace")
    columns = ["RunId","Seed","Scenario","Termination","Steps", ...
        "SimulatedSeconds","Return","Waypoints","FinalErrorM"];
    assert(isequaln(logged(end,columns),runs(press,columns)),"Seeded log values changed")
    assert(isequal(before,snapshot(validationFolder)),"Randomize wrote into validation")
end
close(fig)
fprintf("Random scenarios, log/trace agreement, plots, deterministic append and replay passed.\n")
end

function runs = checkLog(folder,model,cfg)
% Recompute log values and actual termination from each saved transition trace.
runs = readtable(fullfile(folder,"runs-log.csv"),TextType="string");
assert(numel(unique(runs.RunId))==height(runs))
for k = 1:height(runs)
    trace = readtable(fullfile(folder,runs.RunId(k)+".csv"));
    assert(width(trace)==49 && isequal(trace.Step,(1:height(trace))'))
    assert(all(trace.Done(1:end-1)==0) && trace.Done(end)==1)
    reason = "";
    if trace.SuccessEvent(end)
        reason = "success";
    elseif trace.TimeoutEvent(end)
        reason = "timeout";
    else
        reason = pandaSafety(model,trace{end,compose("Candidate%d",1:7)}');
        assert(any(reason==["joint_limit","self_collision"]) ...
            && trace.Reward(end)==-cfg.reward.failure)
        assert(all(trace{end,compose("Increment%d",1:7)}==0))
    end
    assert(runs.Termination(k)==reason && runs.Steps(k)==height(trace))
    assert(abs(runs.Return(k)-sum(trace.Reward))<1e-10)
    assert(abs(runs.SimulatedSeconds(k)-height(trace)*cfg.dt)<1e-12)
    assert(runs.Waypoints(k)==trace.Completed(end) && abs(runs.FinalErrorM(k)-trace.ErrorM(end))<1e-12)
    assert(all(isfile(fullfile(folder,runs.RunId(k)+["-reward.png","-return.png"]))))
end
assert(isfile(fullfile(folder,"total-return.png")))
end

function files = snapshot(folder)
% Names, sizes and modification times catch accidental writes without rehashing runs.
items = dir(fullfile(folder,"**","*"));
items = items(~[items.isdir]);
files = sortrows(table(string(fullfile({items.folder},{items.name}))', ...
    [items.bytes]',[items.datenum]',VariableNames=["Path","Bytes","Modified"]));
end

function closeIfOpen(fig)
if isgraphics(fig)
    close(fig)
end
end
