function replay = appReplay(item,ax)
% Show one saved test route; the app owns the playback buttons and the axes.
% r.render(k) draws step k (0 is the reset), r.frame(k) gives its numbers, r.close() clears the axes.
[episode,cfg,label] = readEpisode(item);
model = pandaModel(cfg);
episode.initialPosition = pandaPose(model,episode.q0);
% Shared episodeFrame expects absolute completed targets; preserve the recorded episode count separately.
displayEpisode = episode;
displayEpisode.trace.Completed = episode.trace.Completed+episode.startWaypoint-1;
n = height(episode.trace); closed = false;
cla(ax); ax.XTickMode = 'auto'; ax.YTickMode = 'auto'; ax.ZTickMode = 'auto';
ax.XLimMode = 'auto'; ax.YLimMode = 'auto'; ax.ZLimMode = 'auto';
hold(ax,'on'); arm = appArm(ax,episode.q0);
hold(ax,'on'); grid(ax,'on'); axis(ax,'equal'); view(ax,45,25); ax.Color = [1 1 1]; ax.Box = 'on'; ax.FontSize = 11;
axtoolbar(ax,{'rotate','zoomin','zoomout','pan','restoreview'});
reach = [episode.targets [0;0;0]]; % Fixed limits around base and targets keep the robot steady and large.
xlim(ax,[min(reach(1,:))-0.35 max(reach(1,:))+0.35]); ylim(ax,[min(reach(2,:))-0.35 max(reach(2,:))+0.35]); zlim(ax,[0 1.15]);
ax.CameraViewAngleMode = 'auto'; ax.CameraTargetMode = 'auto'; ax.CameraPositionMode = 'auto';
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
    'close',@closeReplay,'figure',[],'dt',cfg.dt,'holdSteps',cfg.holdSteps,'camera',@setCamera);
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
        assert(~closed && isgraphics(ax),'app:replay','Replay is closed.');
        frame = getFrame(index);
        arm.pose(frame.q);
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
    end

    function setCamera(index)
        angles = [45 25;0 90;0 0;90 0]; view(ax,angles(index,:));
        ax.XLim = initialLimits(1,:); ax.YLim = initialLimits(2,:); ax.ZLim = initialLimits(3,:);
        ax.CameraViewAngleMode = 'auto'; ax.CameraTargetMode = 'auto'; ax.CameraPositionMode = 'auto';
    end
    function closeReplay(varargin)
        if closed, return; end
        closed = true;
        if isgraphics(ax), cla(ax); end
    end
end

function [episode,cfg,label] = readEpisode(item)
saved = load(fullfile(item.folder,"cases.mat"),"cases","cfg");
cfg = saved.cfg;
rows = readtable(fullfile(item.folder,"episodes.csv"),TextType="string");
row = rows(rows.Controller==item.controller & rows.CaseId==item.caseId,:);
found = find(string({saved.cases.id})==item.caseId,1);
assert(height(row)==1 && ~isempty(found),"app:replay","This saved route is missing or incomplete.")
trace = readtable(fullfile(item.folder,item.controller+"-"+item.caseId+".csv"),TextType="string");
assert(height(trace)>0,"app:replay","This saved route has no recorded steps.")
caseId = item.caseId; q0 = saved.cases(found).q0; targets = saved.cases(found).targets;
outcome = row.Termination; startWaypoint = 1; resetSource = "Saved case start";
label = item.label;
episode = struct('trace',trace,'caseId',caseId,'q0',q0,'targets',targets,'outcome',outcome, ...
    'startWaypoint',startWaypoint,'resetSource',resetSource);
end
