function file = freeze_controllers(sacPolicy,td3Policy)
% Record the hashes of both policies, the IK controller and the shared source.
% evaluate("final",...) refuses to run if any of them changes afterwards.
cfg = projectConfig;
[~,sac] = loadFrozen(sacPolicy,cfg);
[~,td3] = loadFrozen(td3Policy,cfg);
assert(sac.method=="sac" && td3.method=="td3","Pass the SAC policy first, then TD3")
root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
file = fullfile(root,"output","freeze.json");
assert(~isfile(file),"A freeze already exists: %s",file)
record = struct("created",string(datetime("now")),"sac",sac.sha256,"td3",td3.sha256, ...
    "ik",fileHash(which("makeIKController")),"source",sharedSourceFingerprint, ...
    "sacFile",sacPolicy,"td3File",td3Policy,"sacStep",sac.globalStep,"td3Step",td3.globalStep);
fid = fopen(file,"w","n","UTF-8");
fprintf(fid,"%s\n",jsonencode(record,PrettyPrint=true));
fclose(fid);
end
