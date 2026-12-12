function td3EvalState(evalDir,status,message,extra)
% Write eval-state.json (td3-eval-state/1) atomically. The launcher writes it only before the worker
% exists (or when the worker cannot start); after that td3_evaluate is the only writer.
arguments
    evalDir (1,1) string
    status (1,1) string
    message (1,1) string
    extra (1,1) struct = struct()
end
[~,id] = fileparts(evalDir);
s = struct("schema","td3-eval-state/1","evalId",id,"status",status,"message",message, ...
    "updatedAt",string(datetime("now",Format="yyyy-MM-dd'T'HH:mm:ss")));
for key = string(fieldnames(extra)).'
    s.(key) = extra.(key);
end
tmp = fullfile(evalDir,"eval-state.json."+matlabProcessID+".tmp");
writelines(string(jsonencode(s,PrettyPrint=true)),tmp)
movefile(tmp,fullfile(evalDir,"eval-state.json"),"f")
end
