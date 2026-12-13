function y = timeAwareV1(raw,gain)
% Raw 20-by-batch transitions only. Existing network standardization follows.
assert(size(raw,1)==20 && all(isfinite(raw),'all'))
assert(isscalar(gain) && isfinite(gain) && gain>0)
assert(all(raw(13,:)>=0 & raw(13,:)<=1))
y = raw;
y(8:10,:) = gain.*raw(8:10,:);
end
