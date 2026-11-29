function folder = checkVisualModel(cfg)
% Verify that importing appearance changes neither transforms nor collisions.

%% 1. Load both appearances on the same kinematics
model = pandaModel(cfg); visual = pandaVisualModel(model);
stream = RandStream("mt19937ar",Seed=464129);
maxFKDifference = 0; sameCollisions = true;

%% 2. Compare all body transforms and collisions
for k = 1:20
    q = [model.lower+(model.upper-model.lower).*rand(stream,7,1);model.gripper];
    % Matching just the hand position could miss a wrongly attached link or finger.
    for body = string(model.tree.BodyNames)
        difference = norm(getTransform(model.tree,q,body)-getTransform(visual,q,body),'fro');
        maxFKDifference = max(maxFKDifference,difference);
    end
    original = checkCollision(model.tree,q,SkippedSelfCollisions=model.collisionSkips);
    imported = checkCollision(visual,q,SkippedSelfCollisions=model.collisionSkips);
    sameCollisions = sameCollisions && isequal(original,imported);
end

%% 3. Record equivalence
assert(maxFKDifference<1e-12 && sameCollisions);
folder = makeRunFolder("visual-checks");
writeRunMetadata(folder,struct("matlab",version,"samples",20, ...
    "maxFullTransformDifference",maxFKDifference,"identicalCollisionOutcomes",sameCollisions));
disp(folder)
end
