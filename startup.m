function startup
% Make paths independent of the current MATLAB working directory.
root = fileparts(mfilename("fullpath"));
addpath(fullfile(root,"config"), fullfile(root,"scripts"), fullfile(root,"tests"))
addpath(genpath(fullfile(root,"src")))
end
