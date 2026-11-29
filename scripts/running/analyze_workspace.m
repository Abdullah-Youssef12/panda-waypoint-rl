function folder = analyze_workspace(count,cfg)
% Sample Panda positions and colour them by translational manipulability.
% Plot styling is adapted from my earlier Doritos project; see plotWorkspaceSamples.
if nargin<2
    cfg = projectConfig;
end
if nargin<1
    count = cfg.workspaceSamples;
end
validateattributes(count,{'double'},{'scalar','integer','positive','finite'})

%% 1. Draw reproducible joint configurations
model = pandaModel(cfg);
stream = RandStream("mt19937ar",Seed=cfg.workspaceSeed);
Q = zeros(count,7); XYZ = zeros(count,3); safe = false(count,1);
manipulability = zeros(count,1);
for k = 1:count
    q = model.lower+(model.upper-model.lower).*rand(stream,7,1);
    Q(k,:) = q'; XYZ(k,:) = pandaPose(model,q)';
    safe(k) = pandaSafety(model,q)=="";
    J = geometricJacobian(model.tree,[q;model.gripper],model.frame);
    % MATLAB puts linear velocity in rows 4:6; exclude the fixed fingers.
    Jv = J(4:6,1:7);
    % The singular-value product measures the translational velocity volume.
    manipulability(k) = prod(svd(Jv));
end

%% 2. Save positions, safety flags and dexterity
inBox = all(XYZ>=cfg.workspaceMin' & XYZ<=cfg.workspaceMax',2);
assert(all(isfinite(manipulability)) && all(manipulability>=0));
folder = makeRunFolder("workspace");
samples = [array2table(Q,VariableNames=compose("Q%d",1:7)), ...
    array2table(XYZ,VariableNames=["X","Y","Z"]), ...
    table(safe,inBox,manipulability)];
writetable(samples,fullfile(folder,"workspace-samples.csv"))
save(fullfile(folder,"workspace.mat"),"samples","cfg")

%% 3. Plot the safe workspace and task box
fig = figure(Visible="off",Theme="light",Color="white",Position=[100 100 1400 720]);
tiledlayout(1,2,Padding="loose",TileSpacing="loose")
for panel = 1:2
    nexttile
    selected = safe;
    if panel==2
        selected = safe & inBox;
    end
    plotWorkspaceSamples(gca,samples(selected,:),cfg);
    cb = colorbar; cb.Label.String = "Translational manipulability (m^3)";
    titles = ["Collision-free sampled workspace","Samples inside the task box"];
    title(titles(panel))
end
exportgraphics(fig,fullfile(folder,"workspace-manipulability.png"),Resolution=180)
close(fig)
writeRunMetadata(folder,struct("matlab",version,"seed",cfg.workspaceSeed,"samples",count, ...
    "collisionFreeSamples",sum(safe),"safeInsideTaskBox",sum(safe & inBox), ...
    "metric","prod(svd(geometricJacobian rows 4:6, arm columns 1:7))", ...
    "interpretation","Sampled estimate of reachability and configuration-dependent dexterity", ...
    "reference","ahmed-2114/doritos_vs at f65422e5bdbe0684f8b37faed6419d617196c929"));
disp(folder)
end
