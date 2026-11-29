function folder = checkRobotSetup(cfg)
% Check report FK, rotations and the adopted fixed-assembly collision policy.

%% 1. Check the two report poses
model = pandaModel(cfg);
folder = makeRunFolder("robot-checks");
qHome = homeConfiguration(model.tree);
configs = [qHome(1:7),cfg.startCenter];
expected = [0.359500 0;0 0;0.643499 0];
expected(:,2) = [0.307020;0;0.590270];
transforms = zeros(4,4,2);
raw = false(2,1); corrected = raw; positions = zeros(2,3);
pairs = cell(2,1);
% The report numbers are for the hand flange; the task tracks the fingertip point below it.
hand = model; hand.frame = "panda_hand";
tcp = zeros(2,3);
for k = 1:2
    [p,T] = pandaPose(hand,configs(:,k));
    tcp(k,:) = pandaPose(model,configs(:,k))';
    offset = getTransform(model.tree,[configs(:,k);cfg.gripper],cfg.toolFrame,"panda_hand");
    assert(norm(offset-trvec2tform([0 0 cfg.toolOffset]),'fro')<1e-12,"Fingertip point must sit on the hand z axis")
    transforms(:,:,k) = T; positions(k,:) = p';
    assert(norm(p-expected(:,k),Inf)<5e-7,"Report FK mismatch")
    assert(norm(T(1:3,1:3)'*T(1:3,1:3)-eye(3),'fro')<1e-10);
    [raw(k),separation] = checkCollision(model.tree,[configs(:,k);cfg.gripper], ...
        Exhaustive="on",SkippedSelfCollisions="parent");
    [i,j] = find(isnan(separation)); pairs{k} = [i j];
    corrected(k) = checkCollision(model.tree,[configs(:,k);cfg.gripper], ...
        Exhaustive="on",SkippedSelfCollisions=model.collisionSkips);
end
assert(~corrected(2),"qReady rejected by adopted collision policy")

%% 2. Confirm the skipped assembly stays rigid
% A rigid relative transform supports excluding only this fixed assembly overlap.
reference = getTransform(model.tree,[configs(:,2);cfg.gripper],"panda_hand","panda_link7");
stream = RandStream("mt19937ar",Seed=464127);
maxDifference = 0;
for k = 1:100
    q = model.lower+(model.upper-model.lower).*rand(stream,7,1);
    T = getTransform(model.tree,[q;cfg.gripper],"panda_hand","panda_link7");
    maxDifference = max(maxDifference,norm(T-reference,'fro'));
end
assert(maxDifference<1e-10);

%% 3. Save FK and collision diagnostics
% "task-start" is cfg.startCenter (the report's qReady), named as in the robot images.
result = table(["home";"task-start"],positions(:,1),positions(:,2),positions(:,3), ...
    tcp(:,1),tcp(:,2),tcp(:,3),raw,corrected, ...
    VariableNames=["Pose","X","Y","Z","TcpX","TcpY","TcpZ","ParentOnlyCollision","AdoptedPolicyCollision"]);
writetable(result,fullfile(folder,"fk-collision.csv"))
save(fullfile(folder,"robot-checks.mat"),"cfg","transforms","pairs","maxDifference")
writeRunMetadata(folder,struct("matlab",version,"configuration",cfg, ...
    "fixedAssemblySamples",100,"maxTransformDifference",maxDifference, ...
    "collisionPolicy","direct-parent exclusions plus panda_link7/panda_hand", ...
    "distanceComparison","inclusive 0.02 metres using computed double-precision norm"));
disp(result)
end
