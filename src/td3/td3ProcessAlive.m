function alive = td3ProcessAlive(pid)
% True when a process with this id is running on this Windows machine.
alive = false;
if ~isscalar(pid) || ~isfinite(pid) || pid<=0
    return
end
[status,out] = system(sprintf('tasklist /FI "PID eq %d" /NH /FO CSV',round(pid)));
alive = status==0 && contains(string(out),"""" + round(pid) + """");
end
