function checkEpisodeReplay(validationFolder,cfg)
% Check saved-state meaning, scrubbing, case switching and timer cleanup.
% Uses existing evidence only. It creates a live figure but writes no media.
if nargin<2
    settings = load(fullfile(validationFolder,"cases.mat"),"cfg");
    cfg = settings.cfg;
end

%% 1. Check completion steps against the saved task state
saved = load(fullfile(validationFolder,"scripted-cases.mat"),"original","caseData");
trace = readtable(fullfile(validationFolder,"ordered-success.csv"));
model = pandaModel(cfg);
episode = struct("q0",saved.original.q0,"targets",saved.original.targets, ...
    "initialPosition",pandaPose(model,saved.original.q0),"trace",trace,"outcome","success");
frame = episodeFrame(episode,0,cfg);
assert(frame.step==0 && frame.active==1 && frame.completed==0 && frame.dwell==0)
advance = find(trace.WaypointEvent & trace.Completed==1,1);
frame = episodeFrame(episode,advance,cfg);
assert(trace.ActiveWaypoint(advance)==1 && frame.active==2 && frame.dwell==0, ...
    "A completion frame must show the NEXT active target, not the CSV's old target")
assert(abs(frame.distance-norm(frame.position-episode.targets(:,2)))<1e-12)
frame = episodeFrame(episode,height(trace),cfg);
assert(frame.completed==4 && frame.active==4 && frame.dwell==cfg.holdSteps ...
    && frame.outcome=="success")

%% 2. Check controls by invoking the same callbacks as a mouse click
fig = animate_episode(validationFolder,cfg);
cleanup = onCleanup(@()closeIfOpen(fig));
clock = getappdata(fig,"ReplayTimer");
play = findobj(fig,Tag="ReplayPlay");
slider = findobj(fig,Tag="ReplayStep");
picker = findobj(fig,Tag="ReplayEpisode");
banner = findobj(fig,Tag="ReplayBanner");
assert(strcmp(clock.Running,"off"),"Reset must start paused")
play.Callback(play,[]);
assert(strcmp(clock.Running,"on"),"Play must start playback")
play.Callback(play,[]);
assert(strcmp(clock.Running,"off"),"Pause must stop the playback timer")
slider.Value = slider.Max;
slider.Callback(slider,[]);
frame = getappdata(fig,"ReplayFrame");
assert(frame.outcome=="success" && frame.completed==4)
assert(strcmp(banner.String,"success") && banner.ForegroundColor(2)>banner.ForegroundColor(1))
slider.Value = advance;
slider.Callback(slider,[]);
frame = getappdata(fig,"ReplayFrame");
assert(frame.active==2 && frame.outcome=="running","Scrubbing back must clear the terminal banner")
picker.Value = 2;
picker.Callback(picker,[]);
frame = getappdata(fig,"ReplayFrame");
assert(frame.step==0 && frame.dwell==0 && strcmp(clock.Running,"off"))
slider.Value = 5;
slider.Callback(slider,[]);
frame = getappdata(fig,"ReplayFrame");
assert(frame.dwell==5 && frame.completed==0,"The interrupted hold must show its five credited intervals")
slider.Value = slider.Max;
slider.Callback(slider,[]);
frame = getappdata(fig,"ReplayFrame");
assert(frame.outcome=="timeout" && strcmp(banner.String,"timeout"))

%% 3. Check the overlay, random picker and the lifetime of this figure's timer
toggle = findobj(fig,Tag="ReplayWorkspace");
assert(toggle.Value==0,"Workspace must be hidden by default")
if strcmp(toggle.Enable,"on")
    toggle.Value = 1; toggle.Callback(toggle,[]);
    cloud = findobj(fig,Tag="ReplayCloud");
    assert(strcmp(cloud.Visible,"on"))
    toggle.Value = 0; toggle.Callback(toggle,[]);
    assert(strcmp(cloud.Visible,"off"))
end
assert(numel(picker.String)==5,"Expected four terminal demos and a random category")
for choice = 3:4
    picker.Value = choice; picker.Callback(picker,[]);
    slider.Value = slider.Max; slider.Callback(slider,[]);
    frame = getappdata(fig,"ReplayFrame");
    reasons = ["joint_limit","self_collision"];
    assert(frame.outcome==reasons(choice-2) && frame.reward==-cfg.reward.failure, ...
        "Record the failure demos first; each must end with its own safety banner and reward")
    assert(banner.ForegroundColor(1)>banner.ForegroundColor(2))
end
picker.Value = 5; picker.Callback(picker,[]);
randomPicker = findobj(fig,Tag="ReplayRandomCase");
randomPicker.Value = numel(randomPicker.String);
randomPicker.Callback(randomPicker,[]);
frame = getappdata(fig,"ReplayFrame");
resetText = findobj(fig,Tag="ReplayReset");
resetLines = string(resetText.String);
assert(frame.step==0 && frame.completed==0 && contains(resetLines(1),"Case "))
speed = findobj(fig,Tag="ReplaySpeed");
speed.Value = 4; speed.Callback(speed,[]);
assert(abs(clock.Period-round(cfg.dt/2,3))<1e-12)

%% 4. Check the camera is free, survives frame updates and has presets
ax = findobj(fig,Tag="ReplayAxes");
mode = rotate3d(fig);
assert(strcmp(mode.Enable,"on"),"Dragging must rotate the 3D view")
view(ax,[10 60])
slider.Value = 3; slider.Callback(slider,[]);
assert(isequal(round(ax.View),[10 60]),"A frame update must not reset the camera")
viewPicker = findobj(fig,Tag="ReplayView");
viewPicker.Value = 2; viewPicker.Callback(viewPicker,[]);
assert(isequal(round(ax.View),[0 90]),"Top preset must look straight down")
close(fig)
assert(~isvalid(clock),"Closing the replay must delete its timer")
clear cleanup
fprintf("Replay state, controls and cleanup passed; no evidence was generated.\n")
end

function closeIfOpen(fig)
% A failed assertion must still release this figure and its playback timer.
if isgraphics(fig)
    close(fig)
end
end
