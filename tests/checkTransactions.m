function checkTransactions(model,cfg,caseData)
[~,s] = taskReset(model,caseData,cfg);
[~,~,~,clipped] = taskStep(10*ones(7,1),s,model,cfg);
assert(all(clipped.clipped==cfg.maxIncrement),"Increment clipping failed")

[~,s] = taskReset(model,caseData,cfg);
s.q(1) = model.upper(1) - cfg.maxIncrement(1)/2;
assert(pandaSafety(model,s.q)=="","Joint-limit fixture must start in a valid pose")
s.position = pandaPose(model,s.q);
[~,r,done,s] = taskStep([cfg.maxIncrement(1);zeros(6,1)],s,model,cfg);
assert(done && s.reason=="joint_limit" && r<0,"Joint-limit transition failed")

stream = RandStream("mt19937ar",Seed=52);
found = false;
for k = 1:2000
    colliding = model.lower+(model.upper-model.lower).*rand(stream,7,1);
    if pandaSafety(model,colliding)=="self_collision"
        found = true;
        break
    end
end
assert(found,"Could not locate a collision test fixture")
safe = caseData.q0;
for k = 1:20
    mid = (safe+colliding)/2;
    if pandaSafety(model,mid)==""
        safe = mid;
    else
        colliding = mid;
    end
end
assert(all(abs(colliding-safe)<=cfg.maxIncrement) && pandaSafety(model,safe)=="", ...
    "Invalid collision test fixture")
fixture = caseData;
fixture.q0 = safe;
[~,s] = taskReset(model,fixture,cfg);
[~,r,done,s] = taskStep(colliding-safe,s,model,cfg);
assert(done && s.reason=="self_collision" && r<0,"Collision transition failed")
end
