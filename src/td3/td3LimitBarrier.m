function b = td3LimitBarrier(q,model,km)
% TD3-only soft joint-limit penalty (run 5, docs/td3/TUNING.md section 10). km = [k m]: each joint
% within m rad of either end stop costs k*(1-d/m)^2 per step, d its distance to the nearer stop; 0 when
% every joint is at least m inside. Run 4 folded joint 4 or 5 into its stop in every sampled failure:
% the hard limit only punished the crash, so nothing taught the arm to back off before it.
k = km(1); m = km(2);
b = 0;
if k<=0, return, end
d = min(q(:)-model.lower(:),model.upper(:)-q(:));
b = k*sum((max(0,1-max(d,0)/m)).^2);
end
