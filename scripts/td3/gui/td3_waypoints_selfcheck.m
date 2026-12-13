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
% 2. The tab: outside clicks refused, at most 12 points chained in groups of 4, the run's own agent drives.
app = td3_workstation(root,"off"); ui = app.UserData; w = ui.waypoints;
cleanup = onCleanup(@() delete(app));
assert(any(strcmp({ui.tabs.Children.Title},'Waypoints')));
w.place([0.10 0.00]); assert(isempty(w.points()) && contains(ui.footer.Text,'outside'));
pts = [0.45 0.15; 0.55 -0.10; 0.40 -0.20; 0.60 0.20; 0.50 0.00; 0.35 0.10];
for k = 1:6, w.place(pts(k,:)); end
runId = "td3-dev-20261213-035345-755"; % 300k finish run (10/10 development test)
ui.runChoice.Value = char(runId); ui.runChoice.ValueChangedFcn(ui.runChoice,[]);
ui.tabs.SelectedTab = findobj(ui.tabs,'Title','Waypoints'); ui.tabs.SelectionChangedFcn(ui.tabs,[]);
w.run(); r = w.result();
assert(~isempty(r) && r.placed==6 && r.groups==2 && r.reached>=0 && r.reached<=6 && r.steps<=2*cfg.maxSteps && size(r.q,2)==r.steps+1);
assert(contains(w.outcome.Text,"Reached "+r.reached+" of 6"));
assert(~isempty(findall(w.axes,'Type','light')),'Waypoints arm must be lit.');
fprintf('WAYPOINTS reached %d of 6 in %d steps (%s), final %.1f mm\n',r.reached,r.steps,r.reason,1000*r.finalErrorM);
for k = 1:7, w.place([0.40+0.02*k -0.25+0.05*k]); end
assert(size(w.points(),2)==12 && contains(ui.footer.Text,'12 waypoints at most'));
disp('WAYPOINTS_SELFCHECK_PASS');
