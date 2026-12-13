function td3_style_selfcheck(root,capture)
% Read-only style/transport regression on existing run 3. Confirmation is cancelled.
arguments
    root (1,1) string = string(fileparts(fileparts(fileparts(fileparts(mfilename('fullpath'))))))
    capture (1,1) logical = false
end
beforeFigures = numel(findall(groot,'Type','figure')); beforeTimers = numel(timerfindall);
app = td3_workstation(root); cleanup = onCleanup(@() closeIfValid(app));
app.WindowState = 'normal'; app.Position = [24 24 1280 860]; drawnow;
ui = app.UserData;
run3 = 'td3-dev-20261212-100303-651';
assert(any(strcmp(ui.runChoice.ItemsData,run3)),'Run 3 must exist for this read-only check.');
ui.runChoice.Value = run3; ui.runChoice.ValueChangedFcn(ui.runChoice,[]);
ui.presetChoice.Value = 'p3-td3-300k-v2-lr3e-4-actorl2-0'; ui.loadPreset();
% Draft editing changes no saved configuration.
original = ui.settings.Data{1,2};
ui.settings.CellEditCallback(ui.settings,struct('Indices',[1 2],'NewData','style-check-draft'));
assert(strcmp(ui.settings.Data{1,2},'style-check-draft')); ui.loadPreset();
assert(strcmp(ui.settings.Data{1,2},original));
ui.tabs.SelectedTab = findobj(ui.tabs,'Title','Observe');
ui.replayButton.ButtonPushedFcn(ui.replayButton,[]); assert(strcmp(ui.scrub.Enable,'on'),'%s',ui.footer.Text);
assert(numel(ui.scrub.MajorTicks)<=5 && isempty(ui.scrub.MinorTicks));
ui.scrub.Value = min(50,ui.scrub.Limits(2)); ui.scrub.ValueChangedFcn(ui.scrub,[]);
ax = ui.replayAxes;
ui.cameraChoice.Value = 2; ui.cameraChoice.ValueChangedFcn(ui.cameraChoice,[]);
camera = ax.CameraPosition;
ui.scrub.Value = min(51,ui.scrub.Limits(2)); ui.scrub.ValueChangedFcn(ui.scrub,[]);
assert(isequal(camera,ax.CameraPosition),'Playback must preserve the chosen camera.');
ui.cameraChoice.Value = 1; ui.cameraChoice.ValueChangedFcn(ui.cameraChoice,[]);
ui.speedChoice.Value = 2; ui.speedChoice.ValueChangedFcn(ui.speedChoice,[]);
assert(strcmp(ui.playback.Running,'off'));
ui.playButton.ButtonPushedFcn(ui.playButton,[]); pause(0.15);
ui.speedChoice.Value = 0.5; ui.speedChoice.ValueChangedFcn(ui.speedChoice,[]);
assert(strcmp(ui.playback.Running,'on'));
ui.playButton.ButtonPushedFcn(ui.playButton,[]); assert(strcmp(ui.playback.Running,'off'));
ui.speedChoice.Value = 1; ui.speedChoice.ValueChangedFcn(ui.speedChoice,[]);
ui.tabs.SelectedTab = findobj(ui.tabs,'Title','Compare & Tune');
ui.tabs.SelectionChangedFcn(ui.tabs,[]);
ui.compareA.Value = run3;
others = string(ui.compareB.ItemsData); others = others(others~="" & others~=run3);
others = others(arrayfun(@(r) isfile(fullfile(root,"output",r,"policy.mat")),others)); % finished runs: a training run has no tests yet
assert(~isempty(others)); ui.compareB.Value = char(others(1)); ui.compareB.ValueChangedFcn(ui.compareB,[]);
assert(~isempty(ui.differenceTable.Data) && ~isempty(ui.testMetrics.Data));
disp('STYLE_TRANSPORT_COMPARE_PASS');
folder = fullfile(root,'docs','td3','evidence','app-ready');
if capture
    names = {'Configure','Train','Observe','Compare & Tune','Evaluate & Export'};
    files = {'1-configure','2-train','3-observe','4-compare','5-evaluate'};
    for k = 1:numel(names)
        app.WindowState = 'normal'; app.Position = [24 24 1280 860];
        ui.tabs.SelectedTab = findobj(ui.tabs,'Title',names{k}); ui.tabs.SelectionChangedFcn(ui.tabs,[]); drawnow; pause(0.5);
        fprintf('CAPTURE %s position=%s\n',names{k},mat2str(app.Position));
        exportapp(app,fullfile(folder,[files{k} '-styled.png']));
    end
    app.WindowState = 'normal'; app.Position = [24 24 1280 860];
    ui.tabs.SelectedTab = findobj(ui.tabs,'Title','Configure'); figure(app); drawnow;
    savedRuns = td3_list_runs(fullfile(root,'output'));
    cancelTimer = timer('ExecutionMode','singleShot','StartDelay',3, ...
        'TimerFcn',@(~,~) captureAndCancel(app,fullfile(folder,'7-start-confirm-styled.png')));
    timerCleanup = onCleanup(@() deleteIfValid(cancelTimer)); start(cancelTimer);
    ui.startButton.ButtonPushedFcn(ui.startButton,[]); % Opens confirmation only; Escape selects Cancel.
    deleteIfValid(cancelTimer);
    afterRuns = td3_list_runs(fullfile(root,'output'));
    assert(isequal(savedRuns.RunId,afterRuns.RunId),'Confirmation must not launch a worker.');
    disp('START_CONFIRM_CANCEL_PASS');
end
% Resize both compositions and close while playback is active.
app.Position(3) = 1600; drawnow; app.Position(3) = 1280; drawnow;
ui.tabs.SelectedTab = findobj(ui.tabs,'Title','Observe');
ui.tabs.SelectionChangedFcn(ui.tabs,[]);
ui.playButton.ButtonPushedFcn(ui.playButton,[]); close(app);
assert(numel(findall(groot,'Type','figure'))==beforeFigures && numel(timerfindall)==beforeTimers);
fprintf('STYLE_SELFCHECK_PASS figures=%d timers=%d (saved data only)\n',beforeFigures,beforeTimers);
end

function captureAndCancel(app,file)
robot = java.awt.Robot;
try
    % exportapp omits native modal overlays; capture the visible app rectangle instead.
    screen = get(groot,'ScreenSize'); pixels = java.awt.Toolkit.getDefaultToolkit.getScreenSize;
    bounds = app.OuterPosition; scale = [double(pixels.width)/screen(3) double(pixels.height)/screen(4)];
    x = max(0,floor((bounds(1)-screen(1))*scale(1)));
    y = max(0,floor((screen(4)-(bounds(2)-screen(2))-bounds(4))*scale(2)));
    width = min(double(pixels.width)-x,ceil(bounds(3)*scale(1)));
    height = min(double(pixels.height)-y,ceil(bounds(4)*scale(2)));
    image = robot.createScreenCapture(java.awt.Rectangle(x,y,width,height));
    javax.imageio.ImageIO.write(image,'png',java.io.File(char(file)));
catch err
    warning('td3:StyleCapture','%s',err.message);
end
robot.keyPress(java.awt.event.KeyEvent.VK_ESCAPE); robot.keyRelease(java.awt.event.KeyEvent.VK_ESCAPE);
end

function deleteIfValid(t)
if isvalid(t), stop(t); delete(t); end
end

function closeIfValid(f)
if isvalid(f), close(f); end
end
