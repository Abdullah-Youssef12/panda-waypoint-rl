% Waypoints tab check: saved agents only, no training, no seed-301 cases.
root = string(fileparts(fileparts(fileparts(fileparts(mfilename('fullpath'))))));
cd(root); startup
% 1. The playground's reset memory has exactly the shared taskReset fields.
names = @(file) unique(string(regexp(char(extractBetween(fileread(file),"state = struct(",");")),'"(\w+)",','tokens')));
assert(isequal(names(fullfile(root,'src','env','taskReset.m')),names(fullfile(root,'scripts','td3','gui','td3Playground.m'))), ...
    'td3:waypoints','td3Playground reset fields drifted from taskReset section 3.');
cfg = projectConfig;
assert(all(pandaPose(pandaModel(cfg),cfg.startCenter)>=cfg.workspaceMin & pandaPose(pandaModel(cfg),cfg.startCenter)<=cfg.workspaceMax));
% hideIndex: the waypoint number reads 1, nothing else changes; off by default.
obs = (1:20).'; seen = td3Observe(obs,td3Variant(struct("hideIndex",true)));
assert(seen(11)==1 && isequal(seen([1:10 12:20]),obs([1:10 12:20])) && isequal(td3Observe(obs,td3Variant()),obs));
% End reasons are kept: a still controller times out, one that keeps turning joint 7 hits its limit.
one = [0.45;0;0.40];
r = td3Playground(@(o,s) zeros(7,1),one,cfg); assert(r.reason=="timeout" && r.reached==0 && ~r.success);
r = td3Playground(@(o,s) [zeros(6,1);0.01],one,cfg); assert(r.reason=="joint_limit" && r.steps<cfg.maxSteps,"td3:waypoints","Expected a joint-limit stop, got %s",r.reason);
fake = struct("reached",1,"placed",3,"seconds",2,"finalErrorM",0.05,"reason","");
for pair = ["timeout" "out of time"; "joint_limit" "joint limit"; "self_collision" "hit itself"; "success" "made it"].'
    fake.reason = pair(1); assert(contains(td3WaypointsVerdict(fake,"run-x"),pair(2)) && startsWith(td3WaypointsVerdict(fake,"run-x"),"run-x: "));
end
% 2. The tab: outside clicks refused, at most 12 points chained in groups of 4, the run's own agent drives.
app = td3_workstation(root,"off"); ui = app.UserData; w = ui.waypoints;
cleanup = onCleanup(@() delete(app));
assert(any(strcmp({ui.tabs.Children.Title},'Waypoints')));
w.place([0.10 0.00]); assert(isempty(w.points()) && contains(ui.footer.Text,'outside'));
pts = [0.45 0.15; 0.55 -0.10; 0.40 -0.20; 0.60 0.20; 0.50 0.00; 0.35 0.10];
for k = 1:6, w.place(pts(k,:)); end
disp(w.outcome.Text)
runId = "td3-dev-20261213-035345-755"; % 300k finish run (10/10 development test)
ui.runChoice.Value = char(runId); ui.runChoice.ValueChangedFcn(ui.runChoice,[]);
ui.tabs.SelectedTab = findobj(ui.tabs,'Title','Waypoints'); ui.tabs.SelectionChangedFcn(ui.tabs,[]);
w.speed.Value = 2; % check at 2x to keep the selfcheck short
% Mid-playback, a click, a table edit and a tab redraw must wait (a timer fires inside playback drawnow).
before = w.points();
probe = timer(StartDelay=1,UserData=strings(0,1),TimerFcn=@(t,~) set(t,"UserData",midPlayback(w,ui)));
cleanProbe = onCleanup(@() delete(probe)); start(probe);
w.run(); r = w.result(); seen = probe.UserData;
assert(numel(seen)==2 && all(contains(seen,"Wait for the agent")) && isequal(w.points(),before),"td3:waypoints","Edits during playback were not held off.");
assert(startsWith(w.outcome.Text,runId+": "));
assert(~isempty(r) && r.placed==6 && r.groups==2 && r.reached>=0 && r.reached<=6 && r.steps<=2*cfg.maxSteps && size(r.q,2)==r.steps+1);
assert(contains(w.outcome.Text,"Reached "+r.reached+" of 6"));
assert(~isempty(findall(w.axes,'Type','light')),'Waypoints arm must be lit.');
fprintf('WAYPOINTS reached %d of 6 in %d steps (%s), final %.1f mm\n',r.reached,r.steps,r.reason,1000*r.finalErrorM);
% Playback controls: Pause holds the cursor mid-route, the slider moves it, Play finishes the route.
pauser = timer(StartDelay=1,TimerFcn=@(~,~) w.toggle());
start(pauser); w.run(); delete(pauser);
n = size(w.result().q,2);
assert(w.frame()<n && startsWith(w.outcome.Text,"Paused at"),"td3:waypoints","Pause did not hold playback.");
w.seek(0); assert(w.frame()==1);
w.toggle(); assert(w.frame()==n && startsWith(w.outcome.Text,runId+": "),"td3:waypoints","Play did not finish the route (frame %d of %d): %s",w.frame(),n,w.outcome.Text);
% Changing the run or checkpoint mid-playback stops it: no agent animates under another's name.
for picker = [ui.checkpointChoice ui.runChoice]
    first = string(picker.Value); others = setdiff(string(picker.ItemsData),first);
    assert(~isempty(others),"td3:waypoints","Selfcheck needs a second choice in "+picker.Tag+".");
    switcher = timer(StartDelay=1,TimerFcn=@(~,~) set(picker,"Value",char(others(1))));
    start(switcher); w.run(); delete(switcher);
    assert(isempty(w.result()) && startsWith(w.outcome.Text,"Stopped: the run or checkpoint changed"),"td3:waypoints","Playback kept going after a selector changed.");
    picker.Value = char(first);
end
% A change while paused also ends playback: the slider, Restart and Play never show the old agent.
for act = {@() w.seek(0.5), @() w.restart(), @() w.toggle()}
    pauser = timer(StartDelay=1,TimerFcn=@(~,~) w.toggle());
    start(pauser); w.run(); delete(pauser);
    assert(startsWith(w.outcome.Text,"Paused at"),"td3:waypoints","Pause did not hold playback.");
    first = string(ui.checkpointChoice.Value); others = setdiff(string(ui.checkpointChoice.ItemsData),first);
    ui.checkpointChoice.Value = char(others(1));
    act{1}();
    assert(isempty(w.result()) && startsWith(w.outcome.Text,"Stopped: the run or checkpoint changed"),"td3:waypoints","Paused playback survived a selector change.");
    ui.checkpointChoice.Value = char(first);
end
for k = 1:7, w.place([0.40+0.02*k -0.25+0.05*k]); end
assert(size(w.points(),2)==12 && contains(ui.footer.Text,'12 waypoints at most'));
disp('WAYPOINTS_SELFCHECK_PASS');

function seen = midPlayback(w,ui)
% Runs inside the playback loop: each attempt must be refused and leave the points unchanged.
w.place([0.50 0.05]); seen = string(ui.footer.Text);
w.table.CellEditCallback(w.table,struct("Indices",[1 2],"NewData",0.31)); seen(end+1) = string(ui.footer.Text);
w.render();
end
