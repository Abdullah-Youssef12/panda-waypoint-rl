function replay = td3_replay(source,which,options)
% Read saved traces only. Parent=uiaxes embeds rendering; the caller owns transport.
% r.n, r.render(k), r.frame(k), r.trace, r.caseId, r.label, r.close(); k=0 is reset.
% Without Parent a standalone viewer owns its own transport. No media or rollouts.
arguments
    source (1,1) string
    which = 1
    options.Parent = []
end
root = string(fileparts(fileparts(fileparts(mfilename('fullpath')))));
addpath(fullfile(root,'config')); addpath(genpath(fullfile(root,'src')));
addpath(fullfile(root,'scripts','visualization')); addpath(fullfile(root,'scripts','td3','gui'));
[episode,cfg,label] = readEpisode(source,which);
label = label+" | starts at W"+episode.startWaypoint;
model = pandaModel(cfg); visual = pandaVisualModel(model);
episode.initialPosition = pandaPose(model,episode.q0);
% Shared episodeFrame expects absolute completed targets; preserve the recorded episode count separately.
displayEpisode = episode;
displayEpisode.trace.Completed = episode.trace.Completed+episode.startWaypoint-1;
n = height(episode.trace); position = 0; closed = false;
ownedFigure = []; playback = []; scrub = []; caption = []; playButton = []; status = [];
playClock = []; playFrom = 0;
if isempty(options.Parent)
    ownedFigure = uifigure('Name',char(label),'Position',[80 80 1200 850],'Theme','light','CloseRequestFcn',@closeReplay);
    layout = uigridlayout(ownedFigure,[3 2]); layout.RowHeight = {'1x',48,88}; layout.ColumnWidth = {'1.84x',310}; layout.Padding = 8;
    robotPanel = uipanel(layout,'Title','Saved Panda replay','BackgroundColor',[1 1 1]);
    ax = uiaxes(robotPanel,'Units','normalized','OuterPosition',[0 0 1 1]);
    statusPanel = uipanel(layout,'Title','Recorded case','BackgroundColor',[0.96 0.99 1]);
    statusGrid = uigridlayout(statusPanel,[2 1]); statusGrid.RowHeight = {190,'1x'};
    status = td3ReplayStatus(statusGrid);
    uilabel(statusGrid,'Text',label+newline+episode.caseId+newline+ ...
        'Waypoints: pending (grey), active (blue), done (green). Recorded TCP path in blue.', 'WordWrap','on');
    caption = uilabel(layout,'WordWrap','on','FontName','Consolas','FontSize',11); caption.Layout.Column = [1 2];
    controls = uigridlayout(layout,[2 7]); controls.Layout.Column = [1 2];
    controls.RowHeight = {46,34}; controls.ColumnWidth = {86,64,64,64,48,84,'1x'}; controls.Padding = 0;
    playButton = uibutton(controls,'Text','Play','ButtonPushedFcn',@togglePlay);
    uibutton(controls,'Text','Reset','ButtonPushedFcn',@(s,e) seek(0));
    uibutton(controls,'Text','Back','ButtonPushedFcn',@(s,e) seek(max(0,position-1)));
    uibutton(controls,'Text','Step','ButtonPushedFcn',@(s,e) seek(min(n,position+1)));
    scrub = uislider(controls,'Limits',[0 max(1,n)],'MajorTicks',unique(round(linspace(0,n,5))), ...
        'MinorTicks',[],'ValueChangedFcn',@(s,e) seek(round(s.Value))); scrub.Layout.Column = [5 7];
    speedLabel = uilabel(controls,'Text','Speed'); speedLabel.Layout.Row = 2; speedLabel.Layout.Column = 1;
    speed = uidropdown(controls,'Items',{'0.25x','0.5x','1x','2x','4x'},'ItemsData',[0.25 0.5 1 2 4], ...
        'Value',1,'ValueChangedFcn',@speedChanged); speed.Layout.Row = 2; speed.Layout.Column = [2 3];
    cameraChoice = uidropdown(controls,'Items',{'3D view','Top (XY)','Front (XZ)','Side (YZ)'}, ...
        'ItemsData',1:4,'ValueChangedFcn',@(s,e) setCamera(s.Value)); cameraChoice.Layout.Row = 2; cameraChoice.Layout.Column = [4 7];
    playback = timer('ExecutionMode','fixedSpacing','Period',cfg.dt,'BusyMode','drop', ...
        'TimerFcn',@tick,'ErrorFcn',@(s,e) pausePlayback());
    td3_style(ownedFigure,[80 80 1200 850]);
else
    ax = options.Parent;
    assert(isscalar(ax) && (isa(ax,'matlab.ui.control.UIAxes') || isa(ax,'matlab.graphics.axis.Axes')),'td3:ReplayAxes','Parent must be a valid axes or uiaxes.');
end
cla(ax); ax.XTickMode = 'auto'; ax.YTickMode = 'auto'; ax.ZTickMode = 'auto';
ax.XLimMode = 'auto'; ax.YLimMode = 'auto'; ax.ZLimMode = 'auto';
% Robotics show() uses legacy exploration; enable it before adding its camera toolbar.
enableLegacyExplorationModes(ancestor(ax,'figure'));
quiet = warning('off'); % show() warns "Illegal permutation" (no identifier) while placing its corner frame.
show(visual,[episode.q0;model.gripper],Parent=ax,Frames="off",PreservePlot=false);
warning(quiet);
corner = findall(ax.Parent,'Tag','CornerCoordinateFrame'); % It floats outside the axes in app layouts.
if ~isempty(corner), set(findall(corner),'Visible','off'); end % Hidden, not deleted: the toolbox camera listener still uses it.
hold(ax,'on'); grid(ax,'on'); axis(ax,'equal'); view(ax,45,25); ax.Color = [1 1 1]; ax.Box = 'on'; ax.FontSize = 11;
axtoolbar(ax,{'rotate','zoomin','zoomout','pan','restoreview'});
reach = [episode.targets [0;0;0]]; % Fixed limits around base and targets keep the robot steady and large.
xlim(ax,[min(reach(1,:))-0.35 max(reach(1,:))+0.35]); ylim(ax,[min(reach(2,:))-0.35 max(reach(2,:))+0.35]); zlim(ax,[0 1.15]);
ax.CameraViewAngleMode = 'auto'; ax.CameraTargetMode = 'auto'; ax.CameraPositionMode = 'auto'; % show() leaves the camera manual, which overfills app layouts.
xlabel(ax,'X (m)'); ylabel(ax,'Y (m)'); zlabel(ax,'Z (m)');
trail = plot3(ax,episode.initialPosition(1),episode.initialPosition(2),episode.initialPosition(3), ...
    'Color',[0.10 0.43 0.76],'LineWidth',1.6,'DisplayName','Recorded TCP path');
targets = episode.targets;
markers = scatter3(ax,targets(1,:),targets(2,:),targets(3,:),90,'filled','MarkerEdgeColor',[1 1 1],'LineWidth',1);
labels = gobjects(1,size(targets,2));
for k = 1:numel(labels)
    labels(k) = text(ax,0.02,0.96-(k-1)*0.065,"W"+k,'Units','normalized', ...
        'FontWeight','normal','FontSize',10,'Color',[0.18 0.18 0.18]);
end
initialLimits = [ax.XLim; ax.YLim; ax.ZLim];
replay = struct('n',n,'render',@renderFrame,'frame',@getFrame,'trace',episode.trace, ...
    'caseId',episode.caseId,'label',label,'startWaypoint',episode.startWaypoint,'resetSource',episode.resetSource, ...
    'close',@closeReplay,'figure',ownedFigure,'dt',cfg.dt,'holdSteps',cfg.holdSteps,'camera',@setCamera);
renderFrame(0);

    function frame = getFrame(index)
        % Shared episodeFrame determines the accepted pose and active target after a switch.
        frame = episodeFrame(displayEpisode,index,cfg);
        frame.startWaypoint = episode.startWaypoint;
        if index==0
            frame.active = episode.startWaypoint;
            frame.distance = norm(frame.position-episode.targets(:,frame.active));
        else
            frame.completed = episode.trace.Completed(index);
        end
        frame.rewardTarget = []; frame.recordedErrorM = []; frame.increment = [];
        frame.requested = []; frame.clipped = []; frame.reason = "";
        if index>0
            t = episode.trace;
            frame.rewardTarget = t.ActiveWaypoint(index); frame.recordedErrorM = t.ErrorM(index);
            frame.increment = t{index,compose("Increment%d",1:7)};
            frame.requested = t{index,compose("Requested%d",1:7)};
            frame.clipped = t{index,compose("Clipped%d",1:7)};
            if ismember('Reason',t.Properties.VariableNames) && ~ismissing(t.Reason(index))
                frame.reason = string(t.Reason(index));
            end
        end
    end

    function renderFrame(index)
        assert(~closed && isgraphics(ax),'td3:ReplayClosed','Replay is closed.');
        frame = getFrame(index); position = index;
        show(visual,[frame.q;model.gripper],Parent=ax,Frames="off",PreservePlot=false,FastUpdate=true);
        path = [episode.initialPosition.';episode.trace{1:index,{'X','Y','Z'}}];
        set(trail,'XData',path(:,1),'YData',path(:,2),'ZData',path(:,3));
        colors = repmat([0.68 0.71 0.75],size(targets,2),1);
        for j = 1:numel(labels)
            state = " pending";   % Short text states, readable without colour.
            if j<episode.startWaypoint, state = " skipped";
            elseif j<episode.startWaypoint+frame.completed, state = " done"; colors(j,:) = [0.16 0.60 0.36];
            elseif j==frame.active
                state = " active"; colors(j,:) = [0.10 0.43 0.76];
            end
            labels(j).String = "W"+j+state;
        end
        markers.CData = colors;
        if ~isempty(ownedFigure), title(ax,label+" | "+episode.caseId,'Interpreter','none'); end
        if ~isempty(caption) && isvalid(caption)
            caption.Text = compose('Step %d/%d | %.2f s | target W%d | distance %.4f m | dwell %d/%d | %s', ...
                index,n,frame.time,frame.active,frame.distance,frame.dwell,cfg.holdSteps,frame.outcome);
            scrub.Value = index; status.update(frame,index,n,cfg.holdSteps);
        end
    end

    function seek(index)
        pausePlayback(); renderFrame(index);
    end
    function togglePlay(varargin)
        if strcmp(playback.Running,'on'), pausePlayback(); return; end
        if position>=n, renderFrame(0); end
        playFrom = position; playClock = tic; playButton.Text = 'Pause'; start(playback);
    end
    function tick(varargin)
        if closed || ~isgraphics(ax), closeReplay(); return; end
        if position>=n, pausePlayback(); return; end
        due = min(n,playFrom+floor(toc(playClock)*speed.Value/cfg.dt));
        if due>position, renderFrame(due); end
    end
    function pausePlayback()
        if ~isempty(playback) && isvalid(playback), stop(playback); end
        if ~isempty(playButton) && isvalid(playButton), playButton.Text = 'Play'; end
    end
    function speedChanged(varargin)
        if strcmp(playback.Running,'on'), playFrom = position; playClock = tic; end
    end
    function setCamera(index)
        angles = [45 25;0 90;0 0;90 0]; view(ax,angles(index,:));
        ax.XLim = initialLimits(1,:); ax.YLim = initialLimits(2,:); ax.ZLim = initialLimits(3,:);
        ax.CameraViewAngleMode = 'auto'; ax.CameraTargetMode = 'auto'; ax.CameraPositionMode = 'auto';
    end
    function closeReplay(varargin)
        if closed, return; end
        closed = true; pausePlayback();
        if ~isempty(playback) && isvalid(playback), delete(playback); end
        if ~isempty(ownedFigure) && isvalid(ownedFigure), delete(ownedFigure);
        elseif isgraphics(ax), cla(ax); end
    end
end

function [episode,cfg,label] = readEpisode(source,which)
assert(isfolder(source),'td3:ReplaySource','Saved replay source folder is missing.');
training = isfile(fullfile(source,'run.json'));
startWaypoint = 1;
if training
    info = jsondecode(fileread(fullfile(source,'run.json')));
    assert(strcmp(info.schema,'td3-run/1'),'td3:ReplaySchema','Unsupported training schema.');
    cfg = info.configuration;
    validateattributes(which,{'numeric'},{'scalar','integer','positive'});
    index = readtable(fullfile(source,'traces','index.csv'),TextType="string");
    row = find(index.Episode==which,1);
    assert(~isempty(row),'td3:ReplayMissing','Episode %d has no saved trace.',which);
    caseId = string(index.CaseId(row)); outcome = string(index.Outcome(row));
    geometry = jsondecode(fileread(fullfile(source,'cases.json')));
    cases = geometry.("stage"+index.Stage(row));
    traceFile = fullfile(source,index.File(row));
    rows = readtable(fullfile(source,'episodes.csv'),TextType="string");
    if ismember('StartWaypoint',rows.Properties.VariableNames)
        selected = find(rows.Episode==which,1);
        assert(~isempty(selected),'td3:ReplayMissing','Saved episode has no telemetry row.');
        startWaypoint = rows.StartWaypoint(selected);
        validateattributes(startWaypoint,{'numeric'},{'scalar','integer','>=',1,'<=',4});
    end
    label = "Noisy training trace (request already clipped by MATLAB)";
else
    info = jsondecode(fileread(fullfile(source,'eval.json')));
    assert(strcmp(info.schema,'td3-eval/1'),'td3:ReplaySchema','Unsupported evaluation schema.');
    assert(isfield(info,'seed') && isscalar(info.seed) && info.seed~=301, ...
        'td3:ReplaySeed','Only identified development evaluations can be replayed here; final cases remain sealed.');
    % Current evaluator saves native geometry+cfg. Support the contracted JSON layout too.
    if isfile(fullfile(source,'cases.mat'))
        saved = load(fullfile(source,'cases.mat'),'cases','cfg');
        cases = saved.cases; cfg = saved.cfg;
    else
        geometry = jsondecode(fileread(fullfile(source,'cases.json')));
        if isfield(geometry,'cases'), cases = geometry.cases; else, cases = geometry; end
        assert(isfield(info,'configuration'),'td3:ReplayConfig','Evaluation needs saved cfg (cases.mat or eval.json.configuration).');
        cfg = info.configuration;
    end
    rows = readtable(fullfile(source,'episodes.csv'),TextType="string");
    if ismember('Controller',rows.Properties.VariableNames), rows = rows(rows.Controller=="TD3",:); end
    if isnumeric(which)
        validateattributes(which,{'numeric'},{'scalar','integer','positive','<=',height(rows)});
        row = which;
    else
        row = find(rows.CaseId==string(which),1);
    end
    assert(~isempty(row),'td3:ReplayMissing','Evaluation case has no saved trace.');
    caseId = string(rows.CaseId(row));
    traceFile = fullfile(source,"TD3-"+caseId+".csv");
    if ismember('Termination',rows.Properties.VariableNames)
        outcome = string(rows.Termination(row));
    elseif ismember('Outcome',rows.Properties.VariableNames)
        outcome = string(rows.Outcome(row));
    elseif ismember('Reason',rows.Properties.VariableNames)
        outcome = string(rows.Reason(row));
    else
        error('td3:ReplayOutcome','Saved evaluation has no termination column.');
    end
    label = "Greedy frozen evaluation (no exploration, no learning)";
end
if iscell(cases), cases = [cases{:}]; end
row = find(strcmp(string({cases.id}),caseId),1);
assert(~isempty(row),'td3:ReplayGeometry','Saved case %s has no geometry.',caseId);
c = cases(row); targets = c.targets;
if size(targets,2)==3 && size(targets,1)~=3, targets = targets.'; end
assert(size(targets,1)==3 && numel(c.q0)==7,'td3:ReplayGeometry','Invalid saved geometry.');
trace = readtable(traceFile,TextType="string");
required = ["Step","ActiveWaypoint","ErrorM","Reward","Done","Dwell","Completed","X","Y","Z", ...
    compose("Q%d",1:7),compose("Increment%d",1:7),compose("Requested%d",1:7),compose("Clipped%d",1:7)];
assert(all(ismember(required,string(trace.Properties.VariableNames))),'td3:ReplayTrace','Saved trace is missing required columns.');
assert(height(trace)>0 && all(isfinite(trace{:,required}),'all'),'td3:ReplayTrace','Trace is empty or incomplete.');
q0 = c.q0(:);
resetSource = "Saved case q0";
if startWaypoint>1
    if isfield(c,'witness')
        witness = c.witness;
        if size(witness,1)~=7, witness = witness.'; end
        assert(size(witness,1)==7 && size(witness,2)>=startWaypoint,'td3:ReplayGeometry','Invalid saved witness.');
        q0 = witness(:,startWaypoint); resetSource = "Saved case witness";
    else
        % cases.json currently omits witness poses; Increment is the accepted movement (zero on rejection).
        q0 = trace{1,compose("Q%d",1:7)}'-trace{1,compose("Increment%d",1:7)}';
        resetSource = "Reconstructed from first recorded pose minus applied increment (CSV precision)";
    end
end
episode = struct('trace',trace,'caseId',caseId,'q0',q0,'targets',targets,'outcome',outcome, ...
    'startWaypoint',startWaypoint,'resetSource',resetSource);
end
