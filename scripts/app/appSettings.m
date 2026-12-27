function cards = appSettings
% Settings shown in Configure: what each one means, its range and where it lives in projectConfig.
% path is the field inside cfg ("" for the three run choices). only marks a setting one method uses.
c = { ...
% id, label, units, path, editable, [low high integer], only, meaning, why
"method","Algorithm","sac or td3","",true,[],"","Which agent to train.","Everything except the algorithm itself is shared, so the comparison stays fair."
"name","Run name","text","",true,[],"","A short label for this run in the app.","Keeps experiments easy to tell apart."
"mode","Run type","smoke, pilot or main","",true,[],"","smoke: 4,000 steps to check that everything works. pilot: 30,000 Stage 1 steps. main: all three stages.","Only a main run trains the full four-waypoint route."
"budget","Step budget (main runs)","steps","budget",true,[10000 1e7 1],"","Robot steps used by a main run, split 20/30/50% over the three stages.","The agreed budget is 300,000 for both agents. Another value needs new practice routes (about 30 minutes)."
"agentSeed","Agent seed","integer","agentSeed",true,[0 4294967295 1],"","Sets the starting weights and the random choices of a run.","Repeating with 402 and 403 shows how much a result depends on luck. A new seed also rebuilds the practice routes once (about 30 minutes). Pilots always use 451."
"checkpointEvery","Save a policy every","steps","checkpointEvery",true,[100 1e7 1],"","How often the current policy is saved.","If a run stops early, the last saved policy can still be tested."
"learnRate","Learning rate","per update","learner.learnRate",true,[1e-7 1 0],"","Size of each network update, for actor and critics.","Too large makes learning unstable; too small makes it slow."
"discount","Future reward weight","0 to 1","learner.discount",true,[0 1 0],"","How much later rewards count compared with immediate ones.","The big rewards arrive at the end of a hold, so this must stay high."
"miniBatch","Batch size","transitions","learner.miniBatch",true,[1 1e5 1],"","Stored steps used in each update.","64 worked better than 256 in our pilots."
"warmStart","Warm-up","steps","learner.warmStart",true,[0 1e6 1],"","Steps collected before learning starts.","Gives the first updates some variety. Smoke runs always use 300."
"buffer","Replay buffer size","transitions","learner.buffer",true,[1000 1e7 1],"","How many past steps the agent remembers.","300,000 keeps the whole run."
"targetSmooth","Target update factor","0 to 1","learner.targetSmooth",true,[1e-6 1 0],"","How quickly the slow target networks follow the learned ones.","Slow targets keep the critic stable."
"learnEvery","Learn every","steps","learner.learnEvery",true,[1 1e5 1],"","Robot steps between learning rounds.","With 4 batches every 4 steps, both agents get one update per step."
"batchesPerLearn","Batches per learning round","batches","learner.batchesPerLearn",true,[1 1e5 1],"","Updates made in each learning round.","Keep it equal to Learn every for one update per step."
"hiddenUnits","Network width","neurons per layer","hiddenUnits",true,[8 1024 1],"","Width of the two hidden layers.","The same networks are used for both agents."
"entropyWeight","SAC entropy weight","number","sac.entropyWeight",true,[0 10 0],"sac","How strongly SAC is rewarded for staying random while it learns.","Fixed 0.04 passed the pilots; automatic tuning did not."
"noise","TD3 exploration noise","x 0.01 rad","td3.noise",true,[0 1 0],"td3","Random movement added to TD3's actions at the start of training.","TD3 has no randomness of its own, so it needs this to explore."
"noiseMin","TD3 lowest noise","x 0.01 rad","td3.noiseMin",true,[0 1 0],"td3","The noise never falls below this.","Keeps some exploration until the end."
"noiseDecay","TD3 noise decay","per step","td3.noiseDecay",true,[0 1 0],"td3","How fast the exploration noise shrinks.","Less noise late in training helps the agent practise holding still."
"rewardProgress","Reward: progress","per metre","reward.progressPerMetre",true,[0 1e4 0],"","Reward for getting closer to the active waypoint.","The main guidance signal. Changing a reward makes returns incomparable with the final agents."
"rewardWaypoint","Reward: waypoint held","points","reward.waypoint",true,[0 1e4 0],"","Reward for completing one waypoint hold.","Makes finishing a hold worth more than hovering."
"rewardHold","Reward: each hold step","points","reward.hold",true,[0 1e3 0],"","Reward for each step inside 2 cm.","A small nudge to stay inside."
"rewardSuccess","Reward: full route","points","reward.success",true,[0 1e4 0],"","Extra reward for finishing the fourth waypoint.","Marks the real goal."
"rewardFailure","Penalty: unsafe move","points","reward.failure",true,[0 1e4 0],"","Penalty for a joint-limit or self-collision ending.","Unsafe moves must never pay off."
"rewardTimeout","Penalty: out of time","points","reward.timeout",true,[0 1e4 0],"","Penalty for reaching 400 steps.","Discourages stalling."
"clockFloor","Lowest clock shown to the agent","fraction","clockFloor",false,[],"","The remaining-time input never drops below this. The real limit stays 400 steps.","Late waypoints then look like early ones."
"trainSeeds","Practice route seeds","integers","trainSeeds",false,[],"","Seeds of the three sets of practice routes.","Both agents practise on the same routes."
"stageShares","Stage split","fractions","stageShares",false,[],"","Share of the budget given to each stage.","Easy routes first, full routes last."
"maxIncrement","Largest joint move","rad per step","maxIncrement",false,[],"","Every joint move is clipped to this.","The same limit applies to SAC, TD3 and IK."
};
names = ["id","label","units","path","editable","range","only","meaning","why"];
cards = cell2struct(c,names,2);
end
