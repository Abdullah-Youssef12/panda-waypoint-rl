function evals = td3_list_evals(root)
% Index of TD3 evaluation folders (output/td3-eval-*), newest first. Status comes from eval-state.json:
% starting, running, completed, failed; "interrupted" when a starting/running worker process is gone.
% Older folders without eval-state.json count as completed only if eval.json exists. A folder whose records
% cannot be used is "unreadable" with the reason; the rest still load. Never runs or invents an evaluation.
arguments
    root (1,1) string = fullfile(fileparts(fileparts(fileparts(mfilename("fullpath")))),"output")
end
names = ["EvalId","Status","RunId","Checkpoint","Successes","Cases","Waypoints","MedianFinalErrorM","CreatedAt","Message","Folder"];
types = ["string","string","string","string","double","double","double","double","string","string","string"];
evals = table('Size',[0 numel(names)],'VariableTypes',types,'VariableNames',names);
d = dir(fullfile(root,"td3-eval-*"));
d = d([d.isdir]);
for k = 1:numel(d)
    folder = string(fullfile(d(k).folder,d(k).name));
    try
        st = struct("status","unreadable","message","no eval-state.json or eval.json");
        if isfile(fullfile(folder,"eval-state.json")), st = jsondecode(fileread(fullfile(folder,"eval-state.json"))); end
        info = struct;
        if isfile(fullfile(folder,"eval.json")), info = jsondecode(fileread(fullfile(folder,"eval.json"))); end
        status = string(st.status); message = string(st.message);
        if ~isfile(fullfile(folder,"eval-state.json")) && isfield(info,"schema"), status = "completed"; message = ""; end
        if any(status==["starting","running"]) && isfile(fullfile(folder,"worker.pid")) && ...
                ~td3ProcessAlive(str2double(strtrim(fileread(fullfile(folder,"worker.pid")))))
            status = "interrupted"; message = "The evaluation process ended without finishing; start a new evaluation";
        end
        if status=="completed" && ~isfield(info,"successes")
            status = "unreadable"; message = "completed but eval.json is missing or incomplete";
        end
        evals(end+1,:) = {d(k).name,status,pick(info,st,"runId",""),pick(info,st,"checkpoint",""), ...
            pick(info,struct,"successes",NaN),pick(info,struct,"cases",NaN),pick(info,struct,"waypoints",NaN), ...
            pick(info,struct,"medianFinalErrorM",NaN),pick(info,struct,"createdAt",""),message,folder}; %#ok<AGROW>
    catch err
        evals(end+1,:) = {d(k).name,"unreadable","","",NaN,NaN,NaN,NaN,"",string(err.message),folder}; %#ok<AGROW>
    end
end
[~,order] = sort(evals.EvalId,"descend");   % td3-eval-yyyyMMdd-HHmmss-SSS
evals = evals(order,:);
end

function v = pick(a,b,key,default)
v = default;
if isfield(a,key), v = a.(key); elseif isfield(b,key), v = b.(key); end
end
