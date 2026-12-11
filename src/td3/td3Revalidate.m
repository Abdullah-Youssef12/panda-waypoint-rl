function spec = td3Revalidate(spec)
% Rebuild a spec through td3RunSpec, forwarding every field: an unknown field fails, none is dropped.
if ~isfield(spec,"rewardOverrides"), spec.rewardOverrides = struct(); end   % specs from before 12 Dec
args = namedargs2cell(rmfield(spec,intersect(fieldnames(spec),{'schema','mode'})));
spec = td3RunSpec(spec.mode,args{:});
end
