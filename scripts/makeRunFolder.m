function folder = makeRunFolder(kind)
root = fileparts(fileparts(mfilename("fullpath")));
label = string(datetime("now",Format="yyyyMMdd-HHmmss-SSS"));
folder = fullfile(root,"output",kind+"-"+label);
assert(~isfolder(folder),"Run already exists: %s",folder)
mkdir(folder)
end
