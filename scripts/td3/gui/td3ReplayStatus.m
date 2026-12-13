function status = td3ReplayStatus(parent)
% Read-only accepted-frame status; no task or reward calculations live here.
grid = uigridlayout(parent,[8 1]); grid.RowHeight = {26,22,22,22,22,10,22,22};
grid.Padding = 0; grid.RowSpacing = 1; grid.BackgroundColor = parent.BackgroundColor;
outcome = uilabel(grid,'Text','No saved trace loaded','FontSize',15,'FontWeight','bold');
step = uilabel(grid,'Text','Step / time: unavailable');
waypoint = uilabel(grid,'Text','Waypoint: unavailable');
distance = uilabel(grid,'Text','Distance: unavailable');
dwell = uilabel(grid,'Text','Dwell: unavailable');
bar = uipanel(grid,'BorderType','none','BackgroundColor',[0.94 0.95 0.97]);
fill = uipanel(bar,'Units','normalized','Position',[0 0 1 1], ...
    'BorderType','none','BackgroundColor',[0.10 0.43 0.76],'Visible','off');
reward = uilabel(grid,'Text','Step reward: unavailable');
completed = uilabel(grid,'Text','Targets completed: unavailable');
status = struct('update',@update,'reset',@reset,'outcome',outcome,'step',step,'dwell',dwell);
    function update(frame,index,count,holdSteps)
        label = replace(string(frame.outcome),"_"," ");
        if strlength(label)>0, label = upper(extractBefore(label,2))+extractAfter(label,1); end
        outcome.Text = label;
        outcome.FontColor = [0.35 0.39 0.44];
        if frame.outcome=="success"
            outcome.FontColor = [0.16 0.60 0.36];
        elseif ismember(frame.outcome,["joint_limit","self_collision"])
            outcome.FontColor = [0.78 0.18 0.18];
        elseif frame.outcome=="timeout"
            outcome.FontColor = [0.70 0.43 0.05];
        end
        step.Text = compose('Step %d / %d | %.2f s',index,count,frame.time);
        waypoint.Text = compose('Waypoint %d / 4',frame.active);
        distance.Text = compose('Distance %.1f mm',1000*frame.distance);
        dwell.Text = compose('Dwell %d / %d',frame.dwell,holdSteps);
        fraction = min(1,max(0,frame.dwell/holdSteps)); fill.Position(3) = max(eps,fraction); fill.Visible = 'off';
        if fraction>0, fill.Visible = 'on'; end
        reward.Text = compose('Step reward %+.3f',frame.reward);
        total = 4;
        if isfield(frame,'startWaypoint'), total = 5-frame.startWaypoint; end
        completed.Text = compose('Targets completed %d / %d this episode',frame.completed,total);
    end
    function reset()
        outcome.Text = 'No saved trace loaded'; outcome.FontColor = [0.35 0.39 0.44];
        step.Text = 'Step / time: unavailable'; waypoint.Text = 'Waypoint: unavailable';
        distance.Text = 'Distance: unavailable'; dwell.Text = 'Dwell: unavailable';
        reward.Text = 'Step reward: unavailable'; completed.Text = 'Targets completed: unavailable'; fill.Visible = 'off';
    end
end
