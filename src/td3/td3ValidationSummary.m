function s = td3ValidationSummary(results)
% Per-route mean/sample SD, including failures, and a Wilson score 95% interval for success.
% For several seeds, concatenate episodes tables from the SAME frozen policy before calling.
assert(istable(results) && height(results)>0,"td3:eval","Expected nonempty route results")
metrics = ["Success","FinalErrorM","SimulatedSeconds","SquaredActionChangeRad2"];
values = double(results{:,metrics});
assert(all(isfinite(values),"all") && all(values(:,1)==0 | values(:,1)==1) && ...
    all(values(:,2:4)>=0,"all"),"td3:eval","Invalid route metrics")
n = height(results); k = sum(values(:,1)); p = k/n;
z = 1.959963984540054; z2 = z^2;
centre = (p+z2/(2*n))/(1+z2/n);
half = z*sqrt(p*(1-p)/n+z2/(4*n^2))/(1+z2/n);
s = struct("routes",n,"successes",k,"successRate",p, ...
    "successWilson95",[max(0,centre-half) min(1,centre+half)]);
for j = 2:numel(metrics)
    s.(metrics(j)) = struct("mean",mean(values(:,j)),"sd",std(values(:,j),0));
end
end
