function api = td3WaypointsTab(tab,root,selection,say)
% Waypoints tab: click 1-12 points inside the task box; only the selected run's own agent moves the arm.
% selection() returns [runId,checkpointId] from the header; say(message,problem) writes the footer.
cfg = projectConfig; lo = cfg.workspaceMin(:); hi = cfg.workspaceMax(:);
points = zeros(3,0); arm = []; result = []; playing = false; % playing: edits and redraws wait
g = uigridlayout(tab,[1 2]); g.ColumnWidth = {440,'1x'};
left = uigridlayout(g,[5 1]); left.RowHeight = {'1x',34,150,40,64}; left.Padding = 0;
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
outcome = uilabel(left,'Text','Click inside the box to place up to 12 waypoints, then Run the agent.', ...
    'WordWrap','on','FontSize',13,'VerticalAlignment','top');
armPanel = uipanel(g,'Title','The agent driving the arm','BackgroundColor',[1 1 1]); % show() leaves grid sizing
ax = uiaxes(armPanel,'Tag','td3-waypoints-3d','Units','normalized','OuterPosition',[0 0 1 1]);
drawTop();
api = struct('render',@render,'place',@place,'run',@runAgent,'points',@currentPoints,'result',@currentResult, ...
    'outcome',outcome,'top',top,'axes',ax,'table',pointTable,'height',heightSlider);

    % Nested getters read the live values; an anonymous @() points would freeze the empty start list.
    function p = currentPoints(), p = points; end
    function r = currentResult(), r = result; end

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
        drawTop(); if ~isempty(arm), drawArm(cfg.startCenter); end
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
        playing = true; runButton.Enable = 'off'; runButton.Text = 'Agent driving...'; drawnow;
        restore = onCleanup(@() finishPlayback());
        try
            play = td3DataAdapter("playground",root,run,checkpoint,points); % this playback's own copy
        catch err
            result = []; say(err.message,true); return;
        end
        result = play;
        drawTop(); drawArm(cfg.startCenter);
        trail = plot3(ax,play.position(1,1),play.position(2,1),play.position(3,1),'Color',[0.10 0.43 0.76],'LineWidth',1.8);
        clock = tic; k = 1; n = size(play.q,2);
        while k<n && isgraphics(trail) % real-time pace, skipping frames the renderer cannot keep up with
            [nowRun,nowCheckpoint] = selection();
            if nowRun~=run || nowCheckpoint~=checkpoint % another agent chosen: stop, never show one agent under another's name
                result = []; drawTop();
                outcome.Text = "Stopped: the run or checkpoint changed while the agent was driving. Press Run the agent to try the new one.";
                return;
            end
            k = min(n,max(k+1,1+floor(toc(clock)/play.dt)));
            show(arm.visual,[play.q(:,k);arm.model.gripper],Parent=ax,Frames="off",PreservePlot=false,FastUpdate=true);
            set(trail,'XData',play.position(1,1:k),'YData',play.position(2,1:k),'ZData',play.position(3,1:k));
            drawnow limitrate;
        end
        if ~isgraphics(outcome), return; end % window closed mid-playback
        outcome.Text = td3WaypointsVerdict(play,run);
        say("Only the trained agent moved the arm: greedy actions, no learning, every step through the same safety check as training.",false);
    end
    function finishPlayback()
        playing = false;
        if isvalid(runButton), set(runButton,'Enable','on','Text','Run the agent'); end
    end
end
