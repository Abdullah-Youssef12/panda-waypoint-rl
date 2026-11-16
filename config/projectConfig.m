function cfg = projectConfig
% Development defaults. Replace with instructor-supplied settings for assessment.
cfg.approved = false;
cfg.dt = 0.05;
cfg.positionTolerance = 0.02;
cfg.holdSeconds = 0.5;
cfg.holdSteps = round(cfg.holdSeconds / cfg.dt);
cfg.maxSteps = 250;
cfg.maxIncrement = 0.04 * ones(7,1);
cfg.startCenter = [0; -0.45; 0; -2.15; 0; 1.7; 0.75];
cfg.startSpread = [0.12; 0.1; 0.1; 0.12; 0.1; 0.1; 0.1];
cfg.gripper = [0.02; 0.02];
cfg.toolFrame = "panda_hand";
cfg.workspaceMin = [0.22; -0.35; 0.25];
cfg.workspaceMax = [0.75; 0.35; 0.83];
cfg.segmentRange = [0.045 0.105; 0.045 0.105; 0.060 0.165];
cfg.routeSpread = [0.28; 0.18; 0.22; 0.18; 0.20; 0.16; 0.18];
cfg.trainSeeds = [31 32 33];
cfg.validationSeed = 101;
cfg.baselineSeed = 102;
cfg.tuningSeed = 201;
cfg.evaluationSeed = 301;
cfg.agentSeed = 401;
cfg.budget = 300000;
cfg.stageShares = [0.20 0.30 0.50];
cfg.hiddenUnits = 128;
cfg.reward = struct("progressPerMetre",20,"hold",0.05,"waypoint",4, ...
    "success",8,"actionChange",0.01,"stepCost",0.01,"failure",12,"timeout",4);
end
