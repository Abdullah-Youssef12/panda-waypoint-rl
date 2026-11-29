function startup
% Add the active code folders; archived experiments stay off the MATLAB path.
root = fileparts(mfilename("fullpath"));
addpath(fullfile(root,"config"),fullfile(root,"tests"))
addpath(genpath(fullfile(root,"src")))
addpath(genpath(fullfile(root,"scripts")))
end
