% Waypoints tab check: saved agents only, no training, no seed-301 cases.
root = string(fileparts(fileparts(fileparts(fileparts(mfilename('fullpath'))))));
cd(root); startup
% 1. The playground's reset memory has exactly the shared taskReset fields.
names = @(file) unique(string(regexp(char(extractBetween(fileread(file),"state = struct(",");")),'"(\w+)",','tokens')));
assert(isequal(names(fullfile(root,'src','env','taskReset.m')),names(fullfile(root,'scripts','td3','gui','td3Playground.m'))), ...
    'td3:waypoints','td3Playground reset fields drifted from taskReset section 3.');
cfg = projectConfig;
assert(all(pandaPose(pandaModel(cfg),cfg.startCenter)>=cfg.workspaceMin & pandaPose(pandaModel(cfg),cfg.startCenter)<=cfg.workspaceMax));
% 2. The tab: outside clicks refused, at most 4 points, the run's own agent drives.
app = td3_workstation(root,"off"); ui = app.UserData; w = ui.waypoints;
cleanup = onCleanup(@() delete(app));
assert(any(strcmp({ui.tabs.Children.Title},'Waypoints')));
w.place([0.10 0.00]); assert(isempty(w.points()) && contains(ui.footer.Text,'outside'));
pts = [0.45 0.15; 0.55 -0.10; 0.40 -0.20; 0.60 0.20; 0.50 0.00];
for k = 1:5, w.place(pts(k,:)); end
assert(size(w.points(),2)==4 && contains(ui.footer.Text,'4 waypoints at most'));
runId = "td3-dev-20261213-035345-755"; % 300k finish run (10/10 development test)
ui.runChoice.Value = char(runId); ui.runChoice.ValueChangedFcn(ui.runChoice,[]);
ui.tabs.SelectedTab = findobj(ui.tabs,'Title','Waypoints'); ui.tabs.SelectionChangedFcn(ui.tabs,[]);
w.run(); r = w.result();
assert(~isempty(r) && r.placed==4 && r.reached>=0 && r.steps<=cfg.maxSteps && size(r.q,2)==r.steps+1);
assert(contains(w.outcome.Text,"Reached "+r.reached+" of 4"));
assert(~isempty(findall(w.axes,'Type','light')),'Waypoints arm must be lit.');
fprintf('WAYPOINTS reached %d of 4 in %d steps (%s), final %.1f mm\n',r.reached,r.steps,r.reason,1000*r.finalErrorM);
disp('WAYPOINTS_SELFCHECK_PASS');
