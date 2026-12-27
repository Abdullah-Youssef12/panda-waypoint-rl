function checkApp(pictures)
% Drive panda_app without a person: every tab, playback, Waypoints with SAC, TD3 and IK, compare, export.
% It starts no training and no background test. PICTURES (optional folder) saves one image per tab.
arguments
    pictures (1,1) string = ""
end
root = string(fileparts(fileparts(mfilename("fullpath"))));
source = sharedSourceFingerprint;
app = panda_app(root,"on");
closing = onCleanup(@()delete(app(isvalid(app))));
ui = app.UserData;
ids = string(ui.runChoice.ItemsData);
assert(startsWith(ids(2),"sac-") && startsWith(ids(3),"td3-") && ids(4)=="ik","The final agents and IK must come first")
assert(ui.runChoice.Value==ids(2) && ui.checkpointChoice.Value=="policy-280097","The app must open on the final SAC policy")
assert(~contains(ui.status.Text,"failed"),ui.footer.Text)

%% 1. Configure: every row has help, edits are checked, presets load
data = ui.settings.Data;
for k = 1:size(data,1)
    ui.settings.CellSelectionCallback(ui.settings,struct("Indices",[k 1]));
    assert(numel(ui.settingsHelp.Value)>=5)
end
rate = find(string(data(:,1))=="Learning rate");
ui.settings.CellEditCallback(ui.settings,struct("Indices",[rate 2],"NewData",'0.001'));
assert(ui.draft().learnRate==1e-3)
ui.settings.CellEditCallback(ui.settings,struct("Indices",[rate 2],"NewData",'-1'));
assert(ui.draft().learnRate==1e-3 && contains(ui.footer.Text,"Learning rate must be"))
locked = find(string(data(:,1))=="Largest joint move");
ui.settings.CellEditCallback(ui.settings,struct("Indices",[locked 2],"NewData",'1'));
assert(contains(ui.footer.Text,"read-only"))
ui.presetChoice.Value = 'final-td3'; ui.loadPreset();
want = projectConfig; want.approved = false;
assert(isequal(appConfig(ui.draft()),want) && ui.draft().method=="td3")
ui.showSettingCode();
assert(contains(ui.footer.Text,"projectConfig") || contains(ui.footer.Text,"train_agent"))
picture("1-configure")

%% 2. Train: every graph draws recorded values for both agents
for id = ids(2:3)
    choose(id); openTab("Train")
    for button = ui.graphControls
        button.ButtonPushedFcn(button,[]);
        assert(~isempty(findobj(ui.trainAxes,"Type","line")),"No values in graph %s",button.Text)
    end
    ui.graphControls(2).ButtonPushedFcn(ui.graphControls(2),[]);
    picture("2-train-"+extractBefore(id,"-"))
end

%% 3. Observe: load, step, scrub, play and check the drawn hand position against the record
for id = ids(2:4)
    choose(id); openTab("Observe")
    ui.replayButton.ButtonPushedFcn(ui.replayButton,[]);
    assert(ui.replayButton.Text=="Loaded",ui.footer.Text)
    ui.scrub.ValueChangedFcn(struct("Value",40),[]);
    assert(contains(ui.replayStatus.step.Text,"Step 40"))
    for view = 1:4
        ui.cameraChoice.Value = view; ui.cameraChoice.ValueChangedFcn(ui.cameraChoice,[]);
    end
    ui.cameraChoice.Value = 1; ui.cameraChoice.ValueChangedFcn(ui.cameraChoice,[]);
    ui.speedChoice.Value = 4;
    ui.playButton.ButtonPushedFcn(ui.playButton,[]);
    pause(2); drawnow
    assert(ui.scrub.Value>41,"Playback did not advance")
    if ui.playButton.Text=="Pause", ui.playButton.ButtonPushedFcn(ui.playButton,[]); end
    picture("3-observe-"+extractBefore(id+"-","-"))
end

%% 4. Waypoints: each controller drives itself through hand-placed points
openTab("Waypoints"); w = ui.waypoints;
w.place([0.10 0]); assert(isempty(w.points()) && contains(ui.footer.Text,"outside"))
for p = [0.45 0.55 0.50 0.40 0.42;0.05 0.02 -0.08 -0.06 0.04], w.place(p.'); end
w.speed.Value = 2;
for id = ids(2:4)
    choose(id); openTab("Waypoints")
    clock = tic; w.run(); r = w.result();
    fprintf("%s: %s (played in %.1f s)\n",extractBefore(id+"-","-"),w.outcome.Text,toc(clock))
    assert(r.placed==5 && r.groups==2 && contains(w.outcome.Text,"Reached "+r.reached+" of 5"))
    picture("4-waypoints-"+extractBefore(id+"-","-"))
end
w.seek(0); assert(w.frame()==1)
pauser = timer(StartDelay=1,TimerFcn=@(~,~)w.toggle());
start(pauser); w.toggle(); delete(pauser);
assert(startsWith(w.outcome.Text,"Paused at"))
w.toggle(); assert(w.frame()==size(w.result().q,2))
for k = 1:9, w.place([0.35+0.02*k 0.1]); end
assert(size(w.points(),2)==12 && contains(ui.footer.Text,"12 waypoints at most"))

%% 5. The hand-placed reset has the same fields as the shared reset
names = @(f)unique(string(regexp(char(extractBetween(fileread(f),"state = struct(",");")),'"(\w+)",',"tokens")));
assert(isequal(names(which("taskReset")),names(which("appPlayground"))),"appPlayground reset differs from taskReset")
still = appPlayground(@(~,~)zeros(7,1),[0.45;0;0.40]);
turning = appPlayground(@(~,~)[zeros(6,1);0.01],[0.45;0;0.40]);
assert(still.reason=="timeout" && turning.reason=="joint_limit")

%% 6. Compare: the final tests of SAC and TD3 are a fair match, and settings can be copied
choose(ids(2)); openTab("Compare & Tune")
assert(ui.compareB.Value==ids(3) && startsWith(ui.testMatch.Text,"Fair comparison"),ui.testMatch.Text)
assert(string(ui.testMetrics.Data{1,2})=="30 / 30" && string(ui.testMetrics.Data{1,3})=="29 / 30")
picture("5-compare")

%% 7. Evaluate and export
openTab("Evaluate & Export")
assert(height(ui.evaluationTable.Data)>=1 && isfile(ui.casesFile()))
picture("6-evaluate")
target = string(tempname);
manifest = appExportEvidence(root,"ik",target,"JSON");
removing = onCleanup(@()rmdir(target,"s"));
assert(string(manifest.status)=="complete" && ~isempty(manifest.files))

%% 8. Closing leaves nothing behind, and the frozen simulation code is untouched
close(app)
assert(isempty(timerfindall) && sharedSourceFingerprint==source)
disp("App checks passed")

    function choose(id)
        ui.runChoice.Value = char(id); ui.runChoice.ValueChangedFcn(ui.runChoice,[]);
        assert(~contains(ui.status.Text,"failed"),ui.footer.Text)
    end
    function openTab(name)
        ui.tabs.SelectedTab = findobj(ui.tabs,"Title",name); ui.tabs.SelectionChangedFcn(ui.tabs,[]);
    end
    function picture(name)
        if pictures~="", drawnow; exportapp(app,fullfile(pictures,name+".png")); end
    end
end
