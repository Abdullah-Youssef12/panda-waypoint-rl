function cases = td3Cases(model,cfg,seed,count,stage)
% sampleCases with a disk cache. sampleCases is deterministic (own RandStream), so the cache is
% keyed by the shared-code fingerprint and the arguments (reward weights left out: sampleCases
% does not use them). taskReset still re-checks every case.
key = td3Hash(jsonencode(struct("source",sharedSourceFingerprint,"seed",seed,"count",count, ...
    "stage",stage,"cfg",rmfield(cfg,"reward"))));
folder = fullfile(fileparts(fileparts(fileparts(mfilename("fullpath")))),"output","td3-cache");
file = fullfile(folder,"cases-"+extractBefore(key,17)+".mat");
if isfile(file)
    saved = load(file,"cases","key");
    if saved.key==key
        cases = saved.cases;
        return
    end
end
cases = sampleCases(model,cfg,seed,count,stage);
if ~isfolder(folder), mkdir(folder); end
save(file,"cases","key")
end
