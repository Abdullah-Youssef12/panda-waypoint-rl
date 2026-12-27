function appTrainWorker(job)
% Runs in a background MATLAB. Trains one agent from the settings saved in the job folder.
% A timer notes the run folder once it exists and ends the process when Stop run was pressed.
% Policies already saved stay usable; the replay buffer of a stopped run is lost.
job = string(job);
draft = jsondecode(fileread(fullfile(job,"draft.json")));
root = string(fileparts(fileparts(fileparts(mfilename("fullpath")))));
pattern = fullfile(root,"output",draft.method+"-"+draft.mode+"-*");
before = string({dir(pattern).name});
found = "";
watch = timer(ExecutionMode="fixedSpacing",Period=2,TimerFcn=@look);
cleanup = onCleanup(@()stopTimer(watch));
start(watch)
try
    runDir = train_agent(draft.method,draft.mode,appConfig(draft));
    [~,id] = fileparts(string(runDir));
    writelines(id,fullfile(job,"run.txt"))
catch problem
    writelines(problem.message,fullfile(job,"error.txt"))
    writelines("failed",fullfile(job,"finished.txt"))
    rethrow(problem)
end
writelines("completed",fullfile(job,"finished.txt"))

    function look(varargin)
        if found==""
            new = setdiff(string({dir(pattern).name}),before);
            if ~isempty(new)
                found = new(1);
                writelines(found,fullfile(job,"run.txt"))
            end
        end
        if isfile(fullfile(job,"stop.txt"))
            writelines("stopped",fullfile(job,"finished.txt"))
            fclose("all");   % keep the training log complete up to this point
            quit force
        end
    end
end

function stopTimer(watch)
stop(watch); delete(watch);
end
