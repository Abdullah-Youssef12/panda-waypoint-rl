function cfg = projectConfig
% Keep task constants and provisional choices in one readable place.
% Development defaults. Replace with instructor-supplied settings for assessment.

%% 1. Fixed task and robot settings
cfg.approved = false;
cfg.dt = 0.05;
cfg.positionTolerance = 0.02;
cfg.holdSeconds = 0.5;
cfg.holdSteps = round(cfg.holdSeconds / cfg.dt);
cfg.maxSteps = 400;
cfg.maxIncrement = 0.01 * ones(7,1);
cfg.startCenter = [0; -0.785; 0; -2.356; 0; 1.571; 0.785];
cfg.startSpread = [0.12; 0.1; 0.1; 0.12; 0.1; 0.1; 0.1];
cfg.gripper = [0.04; 0.04];
% Tracked point: Franka's hand TCP, between the fingertips, toolOffset metres along the hand z axis.
cfg.toolFrame = "panda_hand_tcp";
cfg.toolOffset = 0.1034;
cfg.workspaceMin = [0.30; -0.30; 0.15];
cfg.workspaceMax = [0.65; 0.30; 0.60];
cfg.segmentRange = [0.045 0.105; 0.045 0.105; 0.060 0.165];
cfg.routeSpread = [0.28; 0.18; 0.22; 0.18; 0.20; 0.16; 0.18];

%% 2. Reproducible seeds and provisional training settings
cfg.trainSeeds = [31 32 33];
cfg.validationSeed = 101;
cfg.baselineSeed = 102;
cfg.tuningSeed = 201;
cfg.evaluationSeed = 301;
cfg.agentSeed = 401;
cfg.budget = 300000;
cfg.stageShares = [0.20 0.30 0.50];
cfg.hiddenUnits = 128;

%% 3. Provisional reward weights
cfg.reward = struct("progressPerMetre",20,"hold",0.05,"waypoint",4, ...
    "success",8,"actionChange",0.01,"stepCost",0.01,"failure",12,"timeout",4);

%% 4. Workspace analysis settings
% workspaceSamples is the random joint-configuration count; workspaceSeed repeats the draw.
% Keep the existing 2,000-sample result until a larger analysis count is selected.
cfg.workspaceSamples = 20000;
cfg.workspaceSeed = 464128;
% Animation replays every saved step at cfg.dt; it does not record a video.
end
