function cfg = projectConfig
% Keep task constants and provisional choices in one readable place.
% Development defaults. Replace with instructor-supplied settings for assessment.

%% 1. Fixed task and robot settings
cfg.approved = true;
cfg.dt = 0.05;
cfg.positionTolerance = 0.02;
cfg.holdSeconds = 0.5;
cfg.holdSteps = round(cfg.holdSeconds / cfg.dt);
cfg.maxSteps = 400;
% Lowest time-remaining fraction shown to a policy. The real limit stays at maxSteps.
cfg.clockFloor = 0.75;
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
cfg.pilotAgentSeed = 451;
cfg.pilotSeed = 1031;
cfg.budget = 300000;
cfg.stageShares = [0.20 0.30 0.50];
cfg.hiddenUnits = 128;

%% 3. Provisional reward weights, shared by SAC and TD3
% Progress 4 uses the weights and joint-limit cost that first let TD3 learn (run 5).
% limit and limitMargin (rad) define limitPenalty. Progress 1-3 used 20 and 4 without it.
cfg.reward = struct("progressPerMetre",50,"hold",0.05,"waypoint",10, ...
    "success",8,"actionChange",0.01,"stepCost",0.01,"failure",12,"timeout",4, ...
    "limit",0.5,"limitMargin",0.3);

%% 3b. Shared curriculum
% Every stage ends at waypoint 4, so the terminal rule never changes between stages.
% curriculumLegs: leg lengths in metres. startShares: share of starts at waypoints 1 to 4.
cfg.curriculumLegs = [0.022 0.032; 0.032 0.075; 0.060 0.165];
cfg.startShares = [0 0 0 1; 0 0 1 0; 0.6 0 0.2 0.2];
cfg.elapsedPerSkipped = 80;
cfg.bankSizes = [1000 500 500];

%% 3c. Shared learner settings
cfg.learner = struct("learnRate",3e-4,"discount",0.99,"targetSmooth",0.005, ...
    "miniBatch",64,"warmStart",2000,"buffer",300000,"learnEvery",4, ...
    "batchesPerLearn",4,"xyzScale",0.10);
% Algorithm-specific choices, fixed by the equal pilots.
cfg.sac = struct("entropy","fixed","entropyWeight",0.04,"targetEntropy",-7);
cfg.td3 = struct("noise",0.3,"noiseMin",0.1,"noiseDecay",1e-5, ...
    "targetNoise",0.2,"targetNoiseLimit",0.5,"policyDelay",2);
cfg.checkpointEvery = 10000;
cfg.selectionFrom = 250000;

%% 4. Workspace analysis settings
% workspaceSamples is the random joint-configuration count; workspaceSeed repeats the draw.
% Keep the existing 2,000-sample result until a larger analysis count is selected.
cfg.workspaceSamples = 20000;
cfg.workspaceSeed = 464128;
% Animation replays every saved step at cfg.dt; it does not record a video.
end
