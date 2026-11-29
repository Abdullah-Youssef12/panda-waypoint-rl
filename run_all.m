function runs = run_all(cfg)
% Run the Progress 2 checks and displays, reusing matching local evidence.

%% 1. Load paths and the visible project settings
startup
if nargin<1
    cfg = projectConfig;
end
fprintf("Progress 2: checks and displays only; settings are in projectConfig.m.\n")

%% 2. Check the robot, imported appearance and agent interfaces
fprintf("Checking report poses and the fixed-assembly collision convention.\n")
runs.robotChecks = runEvidence("robot-checks",cfg,["fk-collision.csv","robot-checks.mat","metadata.json"], ...
    @()checkRobotSetup(cfg));
fprintf("Checking that imported meshes preserve transforms and collision outcomes.\n")
runs.visualChecks = runEvidence("visual-checks",cfg,"metadata.json",@()checkVisualModel(cfg));
fprintf("Checking SAC and TD3 interfaces without learning updates.\n")
runs.agents = runEvidence("agent-interfaces",cfg,"metadata.json",@()checkAgentInterfaces(cfg));

%% 3. Validate the task and inspect the sampled workspace
fprintf("Checking resets, task rules, four scripts and the 30-case random baseline.\n")
runs.validation = runEvidence("validation",cfg, ...
    ["metadata.json","resets.csv","test_results.csv","episodes.csv","summary.csv", ...
    "scripted-cases.mat","ordered-success.csv","interrupted-hold.csv","cases.mat", ...
    "failure-cases.mat","joint-limit.csv","self-collision.csv","failure-summary.csv"],@()validate_env(cfg));
fprintf("Inspecting %d workspace samples and their translational manipulability.\n",cfg.workspaceSamples)
runs.workspace = runEvidence("workspace",cfg, ...
    ["metadata.json","workspace.mat","workspace-samples.csv","workspace-manipulability.png"], ...
    @()analyze_workspace(cfg.workspaceSamples,cfg));

%% 4. Show the imported robot and explore saved episodes
fprintf("Showing imported Panda images at home and the nominal task start.\n")
runs.robot = runEvidence("robot",cfg,["home.png","task-start.png","forward-kinematics.csv"], ...
    @()show_robot(cfg));
for name = ["home","task-start"]
    figure(Name="Panda: "+name,Color="white");
    image(imread(fullfile(runs.robot,name+".png")))
    axis image off
end
fprintf("Opening interactive saved episodes: status, playback and optional workspace.\n")
animate_episode(runs.validation,cfg);
fprintf("Finished. The output guide is output/README.md.\n")
end
