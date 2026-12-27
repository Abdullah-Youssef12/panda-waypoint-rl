function alive = appProcessAlive(pid)
% True when a MATLAB process with this id is running. Checking the name guards against a reused id.
alive = false;
if ~isscalar(pid) || ~isfinite(pid) || pid<=0, return; end
[status,out] = system(sprintf('tasklist /FI "PID eq %d" /FI "IMAGENAME eq MATLAB.exe" /NH /FO CSV',round(pid)));
alive = status==0 && contains(string(out),""""+round(pid)+"""");
end
