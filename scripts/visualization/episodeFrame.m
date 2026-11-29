function frame = episodeFrame(episode,index,cfg)
% Read one accepted state for display, including the state after a target advance.

%% 1. Step zero is the saved reset, not the first transition
trace = episode.trace;
validateattributes(index,{'double'},{'scalar','integer','>=',0,'<=',height(trace)})
frame = struct("q",episode.q0,"position",episode.initialPosition, ...
    "step",0,"time",0,"completed",0,"active",1,"dwell",0, ...
    "reward",0,"outcome","running");
if index>0
    frame.q = trace{index,compose("Q%d",1:7)}';
    frame.position = trace{index,{'X','Y','Z'}}';
    frame.step = trace.Step(index);
    frame.time = frame.step*cfg.dt;
    frame.completed = trace.Completed(index);
    % ActiveWaypoint in the CSV is the OLD target used to calculate reward.
    frame.active = min(frame.completed+1,size(episode.targets,2));
    frame.dwell = trace.Dwell(index);
    frame.reward = trace.Reward(index);
    if trace.Done(index)
        frame.outcome = episode.outcome;
    end
end
frame.distance = norm(frame.position-episode.targets(:,frame.active));
end
