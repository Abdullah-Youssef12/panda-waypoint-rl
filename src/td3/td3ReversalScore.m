function [meanCos,nonPositive,invalid,c] = td3ReversalScore(A,R,floorRad)
% Reversal check of TUNING §9 (F1 fix after Nyx's run 4 preflight, 12 Dec 2026). A, R: 7xN greedy
% actions in rad on the N start observations and on the same observations with the target error negated.
% A pair is valid only when both actions are finite and each has mean |a| >= floorRad (default 0.001 rad,
% the §7 activity floor): stopping is not reversing. An invalid pair scores cosine +1 (no reversal), so it
% cannot lift the mean, and never counts as <= 0. The denominator stays N.
arguments
    A (7,:) double
    R (7,:) double
    floorRad (1,1) double {mustBePositive} = 0.001
end
assert(isequal(size(A),size(R)),"td3:probe","A and R must have the same size")
ok = all(isfinite(A),1) & all(isfinite(R),1) & mean(abs(A),1)>=floorRad & mean(abs(R),1)>=floorRad;
c = ones(1,size(A,2));
c(ok) = sum(A(:,ok).*R(:,ok),1)./(vecnorm(A(:,ok)).*vecnorm(R(:,ok)));
meanCos = mean(c); nonPositive = sum(ok & c<=0); invalid = sum(~ok);
end
