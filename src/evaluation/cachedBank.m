function [cases,starts] = cachedBank(model,cfg,seed,stage,count)
% Reuse the exact saved bank for both agents. The key covers every input that shapes a route.
key = keyHash(jsonencode({sharedSourceFingerprint,seed,stage,count,rmfield(cfg,["reward","sac","td3","learner"])}));
folder = fullfile(fileparts(fileparts(fileparts(mfilename("fullpath")))),"output","banks");
if ~isfolder(folder), mkdir(folder); end
file = fullfile(folder,compose("stage%d-seed%d-n%d-%s.mat",stage,seed,count,extractBefore(key,13)));
if ~isfile(file)
    [cases,starts] = curriculumBank(model,cfg,seed,stage,count);
    save(file,"cases","starts","key","-v7.3")
end
saved = load(file);
assert(saved.key==key,"Saved bank does not match its settings")
cases = saved.cases;
starts = saved.starts;
end

function out = keyHash(text)
digest = java.security.MessageDigest.getInstance("SHA-256");
digest.update(typecast(uint8(unicode2native(text,"UTF-8")),"int8"));
out = string(lower(reshape(dec2hex(typecast(digest.digest(),"uint8"),2).',1,[])));
end
