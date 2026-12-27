function fingerprint = sharedSourceFingerprint
% Identify the exact shared simulation sources used by training and evaluation.

%% Hash the shared training and evaluation sources
% Track the shared simulation, case sampling and training code across runs.
root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
robot = dir(fullfile(root,"src","robot","*.m"));
env = dir(fullfile(root,"src","env","*.m"));
agents = dir(fullfile(root,"src","agents","*.m"));
paths = [fullfile(string({robot.folder}),string({robot.name})), ...
    fullfile(string({env.folder}),string({env.name})), ...
    fullfile(string({agents.folder}),string({agents.name})), ...
    fullfile(root,"src","evaluation",["sampleCases.m","validSegment.m","curriculumBank.m","cachedBank.m"]), ...
    fullfile(root,"scripts","training","train_agent.m")];
% Keep exact source identity so final evaluation cannot silently use another task.
digest = java.security.MessageDigest.getInstance("SHA-256");
for path = sort(paths)
    relative = replace(extractAfter(path,strlength(root)+1),"\","/");
    digest.update(typecast(uint8(unicode2native(relative+newline,"UTF-8")),"int8"));
    code = regexprep(fileread(path),'\r\n?','\n');
    digest.update(typecast(uint8(unicode2native(code,"UTF-8")),"int8"));
    digest.update(int8(0));
end
fingerprint = string(lower(reshape(dec2hex(typecast(digest.digest(),"uint8"),2).',1,[])));
end
