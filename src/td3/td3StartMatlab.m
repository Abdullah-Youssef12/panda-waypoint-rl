function pid = td3StartMatlab(logFile,fn,varargin)
% Start "fn('arg1','arg2',...)" in a hidden background MATLAB (-batch) from the project root.
% Returns the process id. Apostrophes in paths and arguments are escaped, so any checkout path works.
root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
q = @(t) "'"+replace(replace(string(t),"\","/"),"'","''")+"'";
args = strjoin(cellfun(@(a) char(q(a)),varargin,"UniformOutput",false),",");
command = sprintf("cd(%s); startup; %s(%s)",q(root),fn,args);
NET.addAssembly("System");
info = System.Diagnostics.ProcessStartInfo(fullfile(matlabroot,"bin","matlab.exe"), ...
    sprintf('-batch "%s" -logfile "%s"',command,logFile));
info.UseShellExecute = false;
info.CreateNoWindow = true;
pid = double(System.Diagnostics.Process.Start(info).Id);
end
