function report = checkTD3ReversalFloor(run3Dir)
% F1 check (Nyx, run 4 preflight, 12 Dec 2026): stopping is not reversing. Shows that an actor which is
% active on the 10 seed-201 start observations but outputs zero on every reversed observation no longer
% passes the §9 reversal check, then reruns the revised probe on the run 3 and fresh baselines.
% Read-only: no training, nothing written. run3Dir: run 3's folder.
cfg = projectConfig; model = pandaModel(cfg);
cases = sampleCases(model,cfg,cfg.tuningSeed,10,3);
ck = "ckpt-0160083";
actor = getActor(load(fullfile(run3Dir,"checkpoints",ck,"agent.mat"),"agent").agent);
A = zeros(7,10);
for k = 1:10
    a = getAction(actor,{taskReset(model,cases(k),cfg)}); A(:,k) = double(a{1});   % run 3: rad
end
old = @(A,R) sum(A.*R,1)./(vecnorm(A).*vecnorm(R)+eps);   % the cosine as scored at 660497e
report = struct;

% 1. The counterexample: active actions on the originals, zero on every reversed observation
R = zeros(7,10); c0 = old(A,R);
[m,n,bad] = td3ReversalScore(A,R);
fprintf("Counterexample (run 3 %s actions, reversed actions all zero), mean |a| %.4f rad:\n",ck,mean(abs(A),"all"))
fprintf("  old scoring: CosReverse %.3f, ReverseNonPositive %d/10  -> (b) would pass\n",mean(c0),sum(c0<=0))
fprintf("  new scoring: CosReverse %.3f, ReverseNonPositive %d/10, ReverseInvalid %d/10 -> (b) %s\n",m,n,bad,verdict(m,n))
assert(mean(c0)==0 && sum(c0<=0)==10 && m==1 && n==0 && bad==10)
report.zero = [m n bad];

% 2. Near-zero, below the floor, and non-finite reversed actions are invalid too
for tag = ["1e-5 rad","9.9e-4 rad","NaN","Inf"]
    switch tag
        case "1e-5 rad", R = -1e-5*sign(A);
        case "9.9e-4 rad", R = -9.9e-4*sign(A);
        case "NaN", R = -A; R(1,:) = NaN;
        case "Inf", R = -A; R(3,:) = Inf;
    end
    [m,n,bad] = td3ReversalScore(A,R);
    fprintf("Reversed actions %-10s: CosReverse %.3f, ReverseNonPositive %d/10, ReverseInvalid %d/10 -> (b) %s\n", ...
        tag,m,n,bad,verdict(m,n))
    assert(m==1 && n==0 && bad==10)
end

% 3. Half zero: five true reversals and five stops; the stops cannot lift the mean past 0
R = -A; R(:,6:10) = 0;
[m,n,bad] = td3ReversalScore(A,R); c0 = old(A,R);
fprintf("Five reversed, five zero: old %.3f %d/10; new CosReverse %.3f, ReverseNonPositive %d/10, ReverseInvalid %d/10 -> (b) %s\n", ...
    mean(c0),sum(c0<=0),m,n,bad,verdict(m,n))
assert(abs(m)<1e-12 && n==5 && bad==5)

% 4. Controls: a true reversal passes; an actor that ignores the target fails; the floor itself counts
[m,n,bad] = td3ReversalScore(A,-A);
fprintf("True reversal R = -A: CosReverse %.3f, ReverseNonPositive %d/10, ReverseInvalid %d -> (b) %s\n",m,n,bad,verdict(m,n))
assert(abs(m+1)<1e-12 && n==10 && bad==0)
[m,n,bad] = td3ReversalScore(A,A);
fprintf("Ignores the target R = A: CosReverse %.3f, ReverseNonPositive %d/10, ReverseInvalid %d -> (b) %s\n",m,n,bad,verdict(m,n))
assert(abs(m-1)<1e-12 && n==0 && bad==0)
[m,n,bad] = td3ReversalScore(-1e-3*sign(A),1e-3*sign(A));
fprintf("Exactly at the floor (|a| = 0.001 rad): CosReverse %.3f, ReverseNonPositive %d/10, ReverseInvalid %d\n",m,n,bad)
assert(abs(m+1)<1e-12 && n==10 && bad==0)

% 5. The revised probe on the baselines: old columns unchanged, plus ReverseInvalid
T = [td3_actor_probe(run3Dir,["ckpt-0060000","ckpt-0150000","ckpt-0160083"]); ...
    td3_actor_probe("fresh"); ...
    td3_actor_probe("fresh",Variant=struct("inputScale",true,"actionScale",true,"stage1Pool",1000, ...
        "shortEpisodes",[0.2 0.2],"timeFloor",0.75))];
T.Run(4:5) = ["fresh default";"fresh run 4 variant"];
disp(T(:,["Run","Checkpoint","MeanAbsAction","CosDownhill","DownhillPositive","CosReverse","ReverseNonPositive","ReverseInvalid"]))
report.table = T;
end

function v = verdict(m,n)
v = ternary(m<=0 && n>=8,"passes","fails");
end

function out = ternary(c,a,b)
if c, out = a; else, out = b; end
end
