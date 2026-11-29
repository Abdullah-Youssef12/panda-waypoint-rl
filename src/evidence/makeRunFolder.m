function folder = makeRunFolder(kind)
% Give an explicitly requested new run its own output folder.

%% Create a new evidence folder
root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
label = string(datetime("now",Format="yyyyMMdd-HHmmss-SSS"));
folder = fullfile(root,"output",kind+"-"+label);
% Never overwrite another run; run_all checks reuse before requesting a new one.
assert(~isfolder(folder),"Run already exists: %s",folder)
mkdir(folder)
end
