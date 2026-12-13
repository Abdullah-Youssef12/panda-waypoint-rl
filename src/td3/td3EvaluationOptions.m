function [seed,count] = td3EvaluationOptions(cfg,seed,count)
% Validate development-only frozen sampling before loading an agent or making an output folder.
arguments
    cfg (1,1) struct
    seed (1,1) double = NaN
    count (1,1) double = 10
end
if isnan(seed), seed = cfg.tuningSeed; end
validateattributes(seed,{'double'},{'real','finite','integer','>=',0,'<=',2^32-1},mfilename,"Seed")
validateattributes(count,{'double'},{'real','finite','integer','positive'},mfilename,"Count")
assert(~ismember(seed,[cfg.evaluationSeed cfg.trainSeeds(:).' cfg.agentSeed]), ...
    "td3:eval","Final-evaluation and training seeds are reserved")
end
