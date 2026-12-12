function pid = td3StartMatlab(logFile,fn,varargin)
% Start "fn('arg1','arg2',...)" in a hidden background MATLAB (-batch) from the project root.
% Returns the process id. Apostrophes in paths and arguments are escaped, so any checkout path works.
% The process is created by WMI (Win32_Process.Create), so it is not a child of the caller and not in
% the caller's job object: closing or killing the caller, its process tree or the agent that ran it
% leaves the worker running. (Run 3 died at 165k steps when its caller's process tree was killed.)
root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
q = @(t) "'"+replace(replace(string(t),"\","/"),"'","''")+"'";
args = strjoin(cellfun(@(a) char(q(a)),varargin,"UniformOutput",false),",");
command = sprintf("cd(%s); startup; %s(%s)",q(root),fn,args);
commandLine = sprintf('"%s" -batch "%s" -logfile "%s"',fullfile(matlabroot,"bin","matlab.exe"),command,logFile);
NET.addAssembly("System.Management");
process = System.Management.ManagementClass("Win32_Process");
in = process.GetMethodParameters("Create");
in.SetPropertyValue("CommandLine",commandLine);
in.SetPropertyValue("CurrentDirectory",root);
startup = System.Management.ManagementClass("Win32_ProcessStartup").CreateInstance();
startup.SetPropertyValue("ShowWindow",uint16(0));   % SW_HIDE
in.SetPropertyValue("ProcessStartupInformation",startup);
out = process.InvokeMethod("Create",in,[]);
code = double(out.GetPropertyValue("ReturnValue"));
assert(code==0,"td3:start","Win32_Process.Create failed with code %d for %s",code,fn)
pid = double(out.GetPropertyValue("ProcessId"));
end
