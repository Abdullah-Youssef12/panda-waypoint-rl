function api = td3WaypointsTab(tab,root,selection,say)
% Waypoints tab: click 1-12 points inside the task box; only the selected run's own agent moves the arm.
% selection() returns [runId,checkpointId] from the header; say(message,problem) writes the footer.
cfg = projectConfig; lo = cfg.workspaceMin(:); hi = cfg.workspaceMax(:);
points = zeros(3,0); arm = []; result = []; playing = false; % playing: edits and redraws wait
frame = 1; pos = 1; paused = false; trail = []; playedBy = strings(1,2); % playback cursor, shared with the controls
startTcp = pandaPose(pandaModel(cfg),cfg.startCenter); longestLeg = max(cfg.segmentRange(:)); % training legs are at most this long
g = uigridlayout(tab,[1 2]); g.ColumnWidth = {440,'1x'};
left = uigridlayout(g,[7 1]); left.RowHeight = {'1x',34,150,40,34,26,64}; left.Padding = 0;
top = uiaxes(left,'Tag','td3-waypoints-top');
heightRow = uigridlayout(left,[1 3]); heightRow.ColumnWidth = {110,'1x',70}; heightRow.Padding = 0;
uilabel(heightRow,'Text','Height Z (m)','FontWeight','bold');
heightSlider = uislider(heightRow,'Limits',[lo(3) hi(3)],'Value',0.40,'MajorTicks',[],'MinorTicks',[]);
heightText = uilabel(heightRow,'Text','0.40');
heightSlider.ValueChangingFcn = @(s,e) set(heightText,'Text',sprintf('%.2f',e.Value));
heightSlider.ValueChangedFcn = @(s,e) set(heightText,'Text',sprintf('%.2f',s.Value));
pointTable = uitable(left,'ColumnName',{'#','X (m)','Y (m)','Z (m)'},'RowName',{}, ...
    'ColumnEditable',[false true true true],'ColumnWidth',{40,'1x','1x','1x'},'CellEditCallback',@editPoint);
buttons = uigridlayout(left,[1 3]); buttons.Padding = 0;
uibutton(buttons,'Text','Undo last','ButtonPushedFcn',@(s,e) setPoints(points(:,1:end-1)));
uibutton(buttons,'Text','Clear','ButtonPushedFcn',@(s,e) setPoints(zeros(3,0)));
runButton = uibutton(buttons,'Text','Run the agent','FontWeight','bold','ButtonPushedFcn',@runAgent, ...
    'Tooltip','The selected run''s trained agent drives the arm from the start pose. No IK, no planner, no learning.');
playRow = uigridlayout(left,[1 4]); playRow.ColumnWidth = {120,'1x','1x',90}; playRow.Padding = 0;
speedChoice = uidropdown(playRow,'Items',{'0.25x speed','0.5x speed','1x real time','2x speed'},'ItemsData',[0.25 0.5 1 2],'Value',0.5, ...
    'Tooltip','Playback speed; can change while the arm is moving.');
playButton = uibutton(playRow,'Text','Pause','ButtonPushedFcn',@(s,e) togglePlay(),'Enable','off');
uibutton(playRow,'Text','Restart','ButtonPushedFcn',@(s,e) restart(),'Enable','off','Tag','td3-waypoints-restart');
clockLabel = uilabel(playRow,'Text','','HorizontalAlignment','right');
scrub = uislider(left,'Limits',[0 1],'Value',0,'MajorTicks',[],'MinorTicks',[],'Enable','off', ...
    'Tooltip','Drag to look at any moment of the route.','ValueChangingFcn',@(s,e) seek(e.Value));
outcome = uilabel(left,'Text','Click inside the box to place up to 12 waypoints, then Run the agent.', ...
    'WordWrap','on','FontSize',13,'VerticalAlignment','top');
armPanel = uipanel(g,'Title','The agent driving the arm','BackgroundColor',[1 1 1]); % show() leaves grid sizing
ax = uiaxes(armPanel,'Tag','td3-waypoints-3d','Units','normalized','OuterPosition',[0 0 1 1]);
drawTop();
api = struct('render',@render,'place',@place,'run',@runAgent,'points',@currentPoints,'result',@currentResult, ...
    'outcome',outcome,'top',top,'axes',ax,'table',pointTable,'height',heightSlider, ...
    'speed',speedChoice,'toggle',@togglePlay,'restart',@restart,'seek',@seek,'frame',@currentFrame);

    % Nested getters read the live values; an anonymous @() points would freeze the empty start list.
    function p = currentPoints(), p = points; end
    function r = currentResult(), r = result; end
    function f = currentFrame(), f = frame; end

    function drawTop()
        cla(top); hold(top,'on');
        fill(top,[lo(1) hi(1) hi(1) lo(1)],[lo(2) lo(2) hi(2) hi(2)],[0.90 0.95 1],'EdgeColor',[0.10 0.43 0.76], ...
            'LineWidth',1.5,'HitTest','off');
        plot(top,0,0,'ks','MarkerFaceColor',[0.3 0.3 0.3],'MarkerSize',10,'HitTest','off');
        text(top,0.02,0.03,'Robot base','FontSize',10,'HitTest','off');
        for k = 1:size(points,2)
            plot(top,points(1,k),points(2,k),'o','MarkerSize',13,'MarkerFaceColor',pointColor(k),'MarkerEdgeColor','w','HitTest','off');
            text(top,points(1,k),points(2,k),string(k),'HorizontalAlignment','center','Color','w','FontWeight','bold','HitTest','off');
        end
        if ~isempty(result) % the path the agent actually took, seen from above
            plot(top,result.position(1,:),result.position(2,:),'Color',[0.10 0.43 0.76],'LineWidth',1.2,'HitTest','off');
        end
        hold(top,'off'); axis(top,'equal'); xlim(top,[-0.05 0.75]); ylim(top,[-0.40 0.40]);
        grid(top,'on'); box(top,'on'); xlabel(top,'X (m)'); ylabel(top,'Y (m)');
        title(top,'Task box from above: click to place a waypoint');
        disableDefaultInteractivity(top); top.Toolbar.Visible = 'off';
        top.ButtonDownFcn = @(s,e) place(s.CurrentPoint(1,1:2));
    end
    function color = pointColor(k)
        color = [0.45 0.48 0.52];
        if ~isempty(result), color = [0.80 0.25 0.20]; if k<=result.reached, color = [0.16 0.60 0.36]; end, end
    end
    function place(xy)
        if playing, say("Wait for the agent to finish driving.",true); return; end
        point = [xy(:);heightSlider.Value];
        if any(point<lo | point>hi), say("That point is outside the task box; click inside the blue area.",true); return; end
        if size(points,2)>=12, say("12 waypoints at most. Undo or Clear first.",true); return; end
        setPoints([points point]); say("",false);
    end
    function editPoint(~,event)
        if playing, pointTable.Data = [(1:size(points,2)).' round(points.',3)]; say("Wait for the agent to finish driving.",true); return; end
        value = min(max(event.NewData,lo(event.Indices(2)-1)),hi(event.Indices(2)-1)); % clamp into the box
        points(event.Indices(2)-1,event.Indices(1)) = value; setPoints(points);
    end
    function setPoints(next)
        if playing, say("Wait for the agent to finish driving.",true); return; end
        points = next; result = [];
        pointTable.Data = [(1:size(points,2)).' round(points.',3)];
        outcome.Text = "Placed "+size(points,2)+" of up to 12 waypoints. Run the agent to see if it can reach them in order.";
        legs = vecnorm(diff([startTcp points],1,2)); far = find(legs>longestLeg);
        if ~isempty(far) % honest warning: the agent never trained on jumps this long
            outcome.Text = outcome.Text+sprintf(" The leg to point %s is longer than any leg in training (%.0f mm at most), so the agent may fail there.", ...
                strjoin(string(far),", "),1000*longestLeg);
        end
        drawTop(); if ~isempty(arm), drawArm(cfg.startCenter); end
        syncControls();
    end
    function render()
        % Meshes load on the first visit, not at app start.
        if isempty(arm) && ~playing, drawArm(cfg.startCenter); end
    end
    function drawArm(q)
        if isempty(arm)
            model = pandaModel(cfg); arm = struct('model',model,'visual',pandaVisualModel(model));
        end
        cla(ax); enableLegacyExplorationModes(ancestor(ax,'figure'));
        quiet = warning('off'); show(arm.visual,[q;arm.model.gripper],Parent=ax,Frames="off",PreservePlot=false); warning(quiet);
        corner = findall(ax.Parent,'Tag','CornerCoordinateFrame'); if ~isempty(corner), set(findall(corner),'Visible','off'); end
        td3LightArm(ax); hold(ax,'on');
        [bx,by,bz] = ndgrid([lo(1) hi(1)],[lo(2) hi(2)],[lo(3) hi(3)]); corners = [bx(:) by(:) bz(:)];
        edges = [1 2;3 4;5 6;7 8;1 3;2 4;5 7;6 8;1 5;2 6;3 7;4 8];
        for e = edges.', plot3(ax,corners(e,1),corners(e,2),corners(e,3),'Color',[0.10 0.43 0.76 0.5],'LineWidth',1); end
        for k = 1:size(points,2)
            scatter3(ax,points(1,k),points(2,k),points(3,k),110,pointColor(k),'filled','MarkerEdgeColor','w');
            text(ax,points(1,k),points(2,k),points(3,k)+0.05,string(k),'FontWeight','bold','HorizontalAlignment','center');
        end
        grid(ax,'on'); axis(ax,'equal'); view(ax,45,25); ax.Box = 'on';
        xlim(ax,[-0.35 1.0]); ylim(ax,[-0.65 0.65]); zlim(ax,[0 1.15]);
        ax.CameraViewAngleMode = 'auto'; ax.CameraTargetMode = 'auto'; ax.CameraPositionMode = 'auto';
        xlabel(ax,'X (m)'); ylabel(ax,'Y (m)'); zlabel(ax,'Z (m)');
        axtoolbar(ax,{'rotate','zoomin','zoomout','pan','restoreview'});
    end
    function runAgent(varargin)
        if isempty(points), say("Click inside the task box to place 1 to 12 waypoints first.",true); return; end
        [run,checkpoint] = selection();
        if run=="", say("Choose a run at the top first.",true); return; end
        if playing, return; end
        playing = true; paused = false; runButton.Enable = 'off'; runButton.Text = 'Agent driving...'; drawnow;
        restore = onCleanup(@() finishPlayback());
        try
            play = td3DataAdapter("playground",root,run,checkpoint,points); % this playback's own copy
        catch err
            result = []; say(err.message,true); return;
        end
        result = play; playedBy = [run checkpoint]; frame = 1;
        drawTop(); drawArm(cfg.startCenter);
        trail = plot3(ax,play.position(1,1),play.position(2,1),play.position(3,1),'Color',[0.10 0.43 0.76],'LineWidth',1.8);
        scrub.Limits = [0 max(play.dt,(size(play.q,2)-1)*play.dt)];
        animate();
    end
    function animate()
        % Plays from the current frame at the chosen speed; Pause, a slider drag or a selector change ends the loop.
        playing = true; runButton.Enable = 'off'; runButton.Text = 'Agent driving...'; syncControls();
        restore = onCleanup(@() finishPlayback());
        n = size(result.q,2); if frame>=n, frame = 1; end
        pos = frame; last = tic; showFrame();
        while frame<n && isgraphics(trail)
            if ~sameAgent(), return; end
            if paused
                outcome.Text = sprintf("Paused at %.1f of %.1f s. Play, Restart, or drag the slider to look at any moment.", ...
                    (frame-1)*result.dt,(n-1)*result.dt);
                return;
            end
            pos = pos+toc(last)*speedChoice.Value/result.dt; last = tic; % playback clock, skipping frames the renderer cannot keep up with
            if min(n,floor(pos))>frame, frame = min(n,floor(pos)); showFrame(); drawnow limitrate; else, pause(0.005); end
        end
        if ~isgraphics(outcome) || isempty(result), return; end % window closed mid-playback
        outcome.Text = td3WaypointsVerdict(result,playedBy(1));
        say("Only the trained agent moved the arm: greedy actions, no learning, every step through the same safety check as training.",false);
    end
    function ok = sameAgent()
        % Never show one agent's playback under another's name: a run or checkpoint change ends it for good.
        [nowRun,nowCheckpoint] = selection(); ok = nowRun==playedBy(1) && nowCheckpoint==playedBy(2);
        if ok, return; end
        result = []; drawTop(); syncControls();
        outcome.Text = "Stopped: the run or checkpoint changed. Press Run the agent to try the new one.";
    end
    function showFrame()
        show(arm.visual,[result.q(:,frame);arm.model.gripper],Parent=ax,Frames="off",PreservePlot=false,FastUpdate=true);
        set(trail,'XData',result.position(1,1:frame),'YData',result.position(2,1:frame),'ZData',result.position(3,1:frame));
        t = (frame-1)*result.dt; scrub.Value = min(t,scrub.Limits(2));
        clockLabel.Text = sprintf('%.1f / %.1f s',t,(size(result.q,2)-1)*result.dt);
    end
    function togglePlay()
        if playing, paused = true; return; end
        if isempty(result) || ~isgraphics(trail) || ~sameAgent(), return; end
        paused = false; animate();
    end
    function restart()
        if isempty(result) || ~isgraphics(trail) || ~sameAgent(), return; end
        frame = 1; pos = 1;
        if playing, showFrame(); else, paused = false; animate(); end
    end
    function seek(t)
        if isempty(result) || ~isgraphics(trail) || ~sameAgent(), return; end
        paused = true; frame = min(size(result.q,2),1+round(t/result.dt)); pos = frame; showFrame();
    end
    function syncControls()
        if ~isvalid(playButton), return; end
        ready = ~isempty(result) && ~isempty(trail) && isgraphics(trail); state = {'off','on'};
        set([playButton findobj(playRow,'Tag','td3-waypoints-restart') scrub],'Enable',state{1+ready});
        playButton.Text = 'Play'; if playing, playButton.Text = 'Pause'; end
        if ~ready, clockLabel.Text = ''; end
    end
    function finishPlayback()
        playing = false;
        if isvalid(runButton), set(runButton,'Enable','on','Text','Run the agent'); end
        syncControls();
    end
end
