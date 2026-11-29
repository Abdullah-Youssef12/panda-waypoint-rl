function fig = animate_episode(validationFolder,cfg,demo,randomCase)
% Explore saved episodes; Randomize alone writes new runs in a separate session.
% Timer playback keeps the controls usable. No video is recorded.
if nargin<2
    settings = load(fullfile(validationFolder,"cases.mat"),"cfg");
    cfg = settings.cfg;
end

if nargin<3
    demo = "success";
end
if nargin<4
    randomCase = 1;
end

%% 1. Read scripted demos and all saved random cases; do not run controllers
model = pandaModel(cfg);
visual = pandaVisualModel(model);
saved = load(fullfile(validationFolder,"scripted-cases.mat"),"original","caseData");
episodes = makeEpisode("Success","ordered-success",saved.original,"success");
episodes(2) = makeEpisode("Timeout (interrupted hold)","interrupted-hold",saved.caseData,"timeout");
% A separate short demo run can extend older validation without changing its files.
root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
failureFolder = validationFolder;
if ~isfile(fullfile(failureFolder,"failure-cases.mat"))
    folders = dir(fullfile(root,"output","termination-demos-*"));
    for k = numel(folders):-1:1
        candidate = fullfile(folders(k).folder,folders(k).name);
        if ~isfile(fullfile(candidate,"failure-cases.mat"))
            continue
        end
        failure = load(fullfile(candidate,"failure-cases.mat"),"caseData","cfg");
        if isequal(failure.caseData,saved.original) && isequaln(failure.cfg,cfg) ...
                && all(isfile(fullfile(candidate,["joint-limit.csv","self-collision.csv"])))
            failureFolder = candidate;
            break
        end
    end
end
episodes(3) = makeEpisode("Joint limit","joint-limit",saved.original,"joint_limit",failureFolder);
episodes(4) = makeEpisode("Self-collision","self-collision",saved.original,"self_collision",failureFolder);
cases = load(fullfile(validationFolder,"cases.mat"),"baseline");
results = readtable(fullfile(validationFolder,"episodes.csv"),TextType="string");
random = results(results.Controller=="Random",:);
for k = 1:height(random)
    chosen = find(string({cases.baseline.id})==random.CaseId(k),1);
    assert(~isempty(chosen),"Saved random trace has no matching reset case")
    label = "Random "+random.CaseId(k)+" ("+random.Termination(k)+")";
    episodes(end+1) = makeEpisode(label,"Random-"+random.CaseId(k), ...
        cases.baseline(chosen),random.Termination(k)); %#ok<AGROW>
end
demoNames = ["success","timeout","joint_limit","self_collision","random"];
assert(isscalar(string(demo)) && any(string(demo)==demoNames),"Unknown demo name")
validateattributes(randomCase,{'double'},{'scalar','integer','>=',1,'<=',height(random)})
selected = find(demoNames==string(demo));
if selected==5
    selected = 4+randomCase;
end
assert(~isempty(episodes(selected).trace), ...
    "Demo not recorded. Run record_failure_demos(validationFolder) before opening a safety demo.")
index = 0;
doneColour = [0.16 0.60 0.36];
activeColour = [0.10 0.43 0.76];
pendingColour = [0.68 0.71 0.75];

%% 2. Place the arm, status and controls in one quiet figure
fig = figure(Name="Panda: episode replay",Color="white",Theme="light", ...
    Position=[80 80 1200 850],CloseRequestFcn=@closeReplay);
ax = axes(fig,Position=[0.06 0.32 0.54 0.62]);
show(visual,[episodes(selected).q0;model.gripper],Parent=ax,Frames="off",PreservePlot=false);
hold(ax,"on")
trail = plot3(ax,nan,nan,nan,"-",Color=activeColour,LineWidth=1.6);
targets = scatter3(ax,nan(1,4),nan(1,4),nan(1,4),90,pendingColour,"filled", ...
    MarkerEdgeColor="white",LineWidth=1);
labels = gobjects(4,1);
for k = 1:4
    labels(k) = text(ax,0,0,0,"  W"+k,FontSize=10);
end
xlabel(ax,"X (m)"); ylabel(ax,"Y (m)"); zlabel(ax,"Z (m)")
axis(ax,"equal"); grid(ax,"on"); view(ax,45,25)
title(ax,"Accepted hand path and ordered targets")
% Drag the arm to rotate. The axes toolbar adds zoom, pan and restore; frame updates
% only move the robot, so the camera stays wherever it was left.
ax.Tag = "ReplayAxes";
axtoolbar(ax,["rotate","zoomin","zoomout","pan","restoreview"]);
rotate3d(ax,"on")

panel = uipanel(fig,Units="normalized",Position=[0.73 0.32 0.25 0.62], ...
    BackgroundColor="white",BorderType="none");
banner = statusLabel(0.88,0.10,"running",15);
banner.Tag = "ReplayBanner";
stepText = statusLabel(0.76,0.08,"",12);
waypointText = statusLabel(0.66,0.08,"",12);
distanceText = statusLabel(0.56,0.08,"",12);
dwellText = statusLabel(0.46,0.08,"",12);
barAxes = axes(panel,Position=[0.06 0.42 0.88 0.025]);
dwellBar = patch(barAxes,[0 0 0 0],[0 0 1 1],activeColour,EdgeColor="none");
xlim(barAxes,[0 cfg.holdSteps]); ylim(barAxes,[0 1])
set(barAxes,XTick=[],YTick=[],Box="on",Color=[0.94 0.95 0.97])
rewardText = statusLabel(0.29,0.08,"",12);
completedText = statusLabel(0.19,0.08,"",12);
key = statusLabel(0.07,0.06,"Green: done   Blue: active",10);
key.ForegroundColor = [0.3 0.35 0.4];
statusLabel(0.01,0.06,"Grey: pending   Line: hand path",10);

resetText = uicontrol(fig,Style="text",Units="normalized", ...
    Position=[0.07 0.18 0.91 0.11],String="",FontName="FixedWidth",FontSize=10, ...
    HorizontalAlignment="left",BackgroundColor=[0.96 0.97 0.98],Tag="ReplayReset");
picker = uicontrol(fig,Style="popupmenu",Units="normalized", ...
    Position=[0.07 0.11 0.35 0.045], ...
    String={'Success','Timeout (interrupted hold)','Joint limit','Self-collision','Random baseline / session'}, ...
    Value=min(selected,5),Callback=@pickEpisode,Tag="ReplayEpisode");
randomPicker = uicontrol(fig,Style="popupmenu",Units="normalized", ...
    Position=[0.44 0.11 0.18 0.045],String=cellstr(random.CaseId+" ("+random.Termination+")"), ...
    Value=randomCase,Callback=@pickRandom,Tag="ReplayRandomCase");
workspaceToggle = uicontrol(fig,Style="checkbox",Units="normalized", ...
    Position=[0.73 0.11 0.25 0.045],String="Workspace + task box",Value=0, ...
    BackgroundColor="white",Callback=@toggleWorkspace,Tag="ReplayWorkspace");
viewPicker = uicontrol(fig,Style="popupmenu",Units="normalized", ...
    Position=[0.635 0.11 0.085 0.045],String={'3D view','Top (XY)','Front (XZ)','Side (YZ)'}, ...
    Value=1,Callback=@pickView,Tag="ReplayView",Tooltip="Camera preset; drag the arm to rotate");
play = uicontrol(fig,Style="pushbutton",Units="normalized", ...
    Position=[0.07 0.04 0.10 0.045],String="Play",Callback=@playPause,Tag="ReplayPlay");
slider = uicontrol(fig,Style="slider",Units="normalized", ...
    Position=[0.20 0.045 0.40 0.03],Min=0,Max=height(episodes(selected).trace),Value=0, ...
    Callback=@scrub,Tag="ReplayStep");
uicontrol(fig,Style="text",Units="normalized",Position=[0.63 0.04 0.06 0.04], ...
    String="Speed",BackgroundColor="white");
speeds = [0.25 0.5 1 2 4];
speed = uicontrol(fig,Style="popupmenu",Units="normalized", ...
    Position=[0.69 0.04 0.09 0.045],String={'0.25x','0.5x','1x','2x','4x'}, ...
    Value=3,Callback=@changeSpeed,Tag="ReplaySpeed");
randomize = uicontrol(fig,Style="pushbutton",Units="normalized", ...
    Position=[0.81 0.04 0.16 0.045],String="Randomize", ...
    Callback=@randomizeEpisode,Tag="ReplayRandomize");
setappdata(fig,"ReplayRandomFolder","")
% Store the session seed once; every press continues the same shuffled deck.
setappdata(fig,"ReplayRandomSeed",floor(mod(posixtime(datetime("now"))*1000,2^32-1)))

%% 3. Load the newest complete workspace cloud; never resample it here
folders = dir(fullfile(root,"output","workspace-*"));
cloud = gobjects(0); box = gobjects(0); cb = gobjects(0);
for k = numel(folders):-1:1
    sampleFile = fullfile(folders(k).folder,folders(k).name,"workspace-samples.csv");
    if ~folders(k).isdir || ~isfile(sampleFile)
        continue
    end
    samples = readtable(sampleFile);
    [cloud,box] = plotWorkspaceSamples(ax,samples,cfg);
    cloud.Tag = "ReplayCloud";
    cb = colorbar(ax,Position=[0.64 0.38 0.014 0.50]);
    cb.Label.String = "Translational manipulability (m^3)";
    set(cloud,Visible="off"); set(box,Visible="off"); cb.Visible = "off";
    workspaceToggle.Tooltip = folders(k).name+"; saved safe samples only";
    break
end
if isempty(cloud)
    workspaceToggle.Enable = "off";
    workspaceToggle.String = "No saved workspace";
end
ax.Position = [0.06 0.32 0.54 0.62];
limits = {[-1 1],[-1 1],[-0.4 1.3]};
set(ax,XLim=limits{1},YLim=limits{2},ZLim=limits{3})
axis(ax,"manual")

%% 4. Render one stored state at a time; all controls share the same index
clock = timer(ExecutionMode="fixedSpacing",Period=cfg.dt, ...
    TimerFcn=@advance,Name="Panda episode replay");
setappdata(fig,"ReplayTimer",clock)
renderFrame()

    function episode = makeEpisode(label,file,caseData,outcome,folder)
        if nargin<5
            folder = validationFolder;
        end
        trace = table;
        if isfile(fullfile(folder,file+".csv"))
            trace = readtable(fullfile(folder,file+".csv"));
        end
        note = "Start = task-start + seeded per-joint offset (about +/-0.1 rad; repeatable).";
        if file=="interrupted-hold"
            note = "Derived hold-test start inside W1; based on the seeded case, not a fresh offset draw.";
        end
        episode = struct("label",label,"trace",trace,"caseId",string(caseData.id), ...
            "q0",caseData.q0,"targets",caseData.targets,"resetNote",note, ...
            "initialPosition",pandaPose(model,caseData.q0),"outcome",outcome);
    end

    function control = statusLabel(y,h,label,fontSize)
        control = uicontrol(panel,Style="text",Units="normalized", ...
            Position=[0.06 y 0.88 h],String=label,FontSize=fontSize, ...
            HorizontalAlignment="left",BackgroundColor="white");
    end

    function renderFrame
        episode = episodes(selected);
        resetText.String = {char("Case "+episode.caseId+" | start q (rad): ["+ ...
            strjoin(compose("%.3f",episode.q0')," ")+"]"), ...
            char("Offset from task-start (rad): ["+ ...
            strjoin(compose("%+.3f",(episode.q0-cfg.startCenter)')," ")+"]"), ...
            char(episode.resetNote)};
        randomPicker.Enable = "off";
        if selected>4
            randomPicker.Enable = "on";
        end
        frame = episodeFrame(episode,index,cfg);
        show(visual,[frame.q;model.gripper],Parent=ax,Frames="off", ...
            PreservePlot=false,FastUpdate=true);
        targets.XData = episode.targets(1,:);
        targets.YData = episode.targets(2,:);
        targets.ZData = episode.targets(3,:);
        colours = repmat(pendingColour,4,1);
        colours(1:frame.completed,:) = repmat(doneColour,frame.completed,1);
        if frame.completed<4
            colours(frame.active,:) = activeColour;
        end
        targets.CData = colours;
        for target = 1:4
            labels(target).Position = episode.targets(:,target)';
        end
        path = [episode.initialPosition';episode.trace{1:index,{'X','Y','Z'}}];
        trail.XData = path(:,1); trail.YData = path(:,2); trail.ZData = path(:,3);
        stepText.String = sprintf("Step %d / %d   |   %.2f s", ...
            frame.step,height(episode.trace),frame.time);
        waypointText.String = sprintf("Waypoint   %d / 4",frame.active);
        distanceText.String = sprintf("Distance   %.1f mm",1000*frame.distance);
        dwellText.String = sprintf("Dwell   %d / %d",frame.dwell,cfg.holdSteps);
        dwellBar.XData = [0 frame.dwell frame.dwell 0];
        rewardText.String = sprintf("Step reward   %+.3f",frame.reward);
        completedText.String = sprintf("Targets completed   %d / 4",frame.completed);
        banner.String = char(strrep(frame.outcome,"_"," "));
        banner.ForegroundColor = [0.35 0.39 0.44];
        if frame.outcome=="success"
            banner.ForegroundColor = doneColour;
        elseif any(frame.outcome==["joint_limit","self_collision"])
            banner.ForegroundColor = [0.78 0.18 0.18];
        elseif frame.outcome=="timeout"
            banner.ForegroundColor = [0.70 0.43 0.05];
        end
        slider.Value = index;
        slider.Max = height(episode.trace);
        slider.SliderStep = min(1,[1 10]/slider.Max);
        % This also makes displayed state inspectable without exporting a frame.
        setappdata(fig,"ReplayFrame",frame)
        setappdata(fig,"ReplayEpisodeCount",numel(episodes))
        drawnow limitrate nocallbacks
    end

    function advance(~,~)
        if ~isgraphics(fig)
            return
        end
        index = min(index+1,height(episodes(selected).trace));
        renderFrame()
        if index==height(episodes(selected).trace)
            pausePlayback()
        end
    end

    function pausePlayback
        stop(clock)
        play.String = "Play";
    end

    function playPause(~,~)
        if strcmp(clock.Running,"on")
            pausePlayback()
        else
            if index==height(episodes(selected).trace)
                index = 0;
                renderFrame()
            end
            play.String = "Pause";
            start(clock)
        end
    end

    function scrub(~,~)
        pausePlayback()
        index = round(slider.Value);
        renderFrame()
    end

    function pickEpisode(~,~)
        next = picker.Value;
        if next==5
            next = 4+randomPicker.Value;
        end
        selectEpisode(next)
    end

    function pickRandom(~,~)
        selectEpisode(4+randomPicker.Value)
    end

    function selectEpisode(next)
        pausePlayback()
        if isempty(episodes(next).trace)
            picker.Value = min(selected,5);
            errordlg("Run record_failure_demos(validationFolder) to record the safety demos.", ...
                "Demo not recorded");
            return
        end
        selected = next;
        picker.Value = min(selected,5);
        if selected>4
            randomPicker.Value = selected-4;
        end
        index = 0;
        % Reset the slider before rendering a shorter episode.
        slider.Value = 0;
        renderFrame()
    end

    function randomizeEpisode(~,~)
        pausePlayback()
        randomize.Enable = "off";
        randomize.String = "Running...";
        cleanup = onCleanup(@enableRandomize);
        drawnow
        if ~isgraphics(fig)
            return
        end
        [folder,added] = random_runs(1,getappdata(fig,"ReplayRandomSeed"), ...
            Folder=getappdata(fig,"ReplayRandomFolder"),Configuration=cfg, ...
            Show=strcmp(fig.Visible,"on"));
        if ~isgraphics(fig)
            return
        end
        setappdata(fig,"ReplayRandomFolder",folder)
        record = added(1);
        label = "Session "+record.runId+" ("+record.termination+")";
        episode = makeEpisode(label,record.runId,record.caseData,record.termination,folder);
        episode.resetNote = "Scenario: "+record.scenario+" | Seed: "+ ...
            string(record.seed)+". Start uses a seeded per-joint offset.";
        if record.plan.derivedReset
            episode.resetNote = episode.resetNote+" Derived hold-test start inside W1.";
        end
        episodes(end+1) = episode;
        randomPicker.String = [cellstr(string(randomPicker.String));{char(label)}];
        selectEpisode(numel(episodes))
    end

    function enableRandomize
        if isgraphics(randomize)
            randomize.Enable = "on";
            randomize.String = "Randomize";
        end
    end

    function changeSpeed(~,~)
        playing = strcmp(clock.Running,"on");
        stop(clock)
        clock.Period = max(0.001,round(cfg.dt/speeds(speed.Value),3));
        if playing
            start(clock)
        end
    end

    function pickView(~,~)
        % A preset also undoes any zoom or pan, so it doubles as "reset view".
        angles = [45 25; 0 90; 0 0; 90 0];
        set(ax,XLim=limits{1},YLim=limits{2},ZLim=limits{3}, ...
            CameraViewAngleMode="auto",CameraTargetMode="auto")
        view(ax,angles(viewPicker.Value,:))
    end

    function toggleWorkspace(~,~)
        visibility = "off";
        if workspaceToggle.Value
            visibility = "on";
        end
        set(cloud,Visible=visibility); set(box,Visible=visibility); cb.Visible = visibility;
    end

    function closeReplay(~,~)
        if exist("clock","var") && isvalid(clock)
            stop(clock)
            delete(clock)
        end
        delete(fig)
    end
end
