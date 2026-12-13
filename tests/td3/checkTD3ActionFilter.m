function checkTD3ActionFilter
% No training: check the disabled path exactly, filtered shared transitions and continuation guard.
[v,text] = td3Variant;
assert(v.actionFilter==1 && text=="off")
[explicit,t] = td3Variant(struct("actionFilter",1));
assert(isequal(v,explicit) && t==text)
for a = [0 -1 1.1 NaN Inf]
    assert(refuses(@() td3Variant(struct("actionFilter",a))))
end
[filtered,t] = td3Variant(struct("actionFilter",0.25));
assert(contains(t,"action filter alpha 0.25"))
a = (1:7)'/100; previous = -(1:7)'/1000;
assert(isequal(td3FilterAction(a,previous,1),a))
assert(isequal(td3FilterAction(single(a),previous,1),single(a)))
assert(isequal(td3FilterAction(a,previous,0.25),0.25*a+0.75*previous))
cfg = projectConfig; model = pandaModel(cfg);
pos = pandaPose(model,cfg.startCenter);
c = struct("id","filter-check","q0",cfg.startCenter, ...
    "targets",repmat(pos,1,4),"witness",repmat(cfg.startCenter,1,5));
[obs,initial] = taskReset(model,c,cfg);
assert(isequal(obs(14:20),initial.previous))
old = initial; off = initial; smooth = initial;
for k = 1:12
    action = (-1)^k*0.012*ones(7,1);
    [o1,r1,d1,old] = taskStep(action,old,model,cfg);
    request = td3FilterAction(action,off.previous,1);
    [o2,r2,d2,off] = taskStep(request,off,model,cfg);
    assert(isequal(o1,o2) && isequal(r1,r2) && d1==d2 && isequal(old,off))
    request = td3FilterAction(action,smooth.previous,filtered.actionFilter);
    [o3,~,done,smooth] = taskStep(request,smooth,model,cfg);
    assert(isequal(smooth.requested,request))
    assert(isequal(smooth.clipped,min(max(request,-cfg.maxIncrement),cfg.maxIncrement)))
    assert(isequal(o3(14:20),smooth.previous))
    if d1 || done, break, end
end
% The shared safety gate still rejects the filtered unsafe candidate.
unsafe = initial;
action = 100*ones(7,1); unsafe.q = model.upper(:)-0.001;
[~,~,done,unsafe] = taskStep(td3FilterAction(action,unsafe.previous,0.25),unsafe,model,cfg);
assert(done && unsafe.reason=="joint_limit" && all(unsafe.previous==0))
spec = td3RunSpec("dev");
ck = struct("id","fixture","spec",spec,"configuration",cfg);
spec.variant = struct("actionFilter",0.25);
assert(refuses(@() td3Continuation(ck,spec,cfg,"")))
fprintf("PASS action filter: alpha=1 identical observations/rewards/states; formula; observed memory; clip/safety; variant continuation refused\n")
end

function ok = refuses(f)
ok = false;
try, f(); catch, ok = true; end
end
