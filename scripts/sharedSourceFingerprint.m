function fingerprint = sharedSourceFingerprint
% Track the shared simulation, case sampling and training code across runs.
root = fileparts(fileparts(mfilename("fullpath")));
robot = dir(fullfile(root,"src","robot","*.m"));
env = dir(fullfile(root,"src","env","*.m"));
paths = [fullfile(string({robot.folder}),string({robot.name})), ...
    fullfile(string({env.folder}),string({env.name})), ...
    fullfile(root,"src","evaluation","sampleCases.m"), ...
    fullfile(root,"scripts","train_agent.m")];
digest = java.security.MessageDigest.getInstance("SHA-256");
for path = sort(paths)
    code = regexprep(fileread(path),'\r\n?','\n');
    digest.update(typecast(uint8(unicode2native(code,"UTF-8")),"int8"));
    digest.update(int8(0));
end
fingerprint = string(lower(reshape(dec2hex(typecast(digest.digest(),"uint8"),2).',1,[])));
end
