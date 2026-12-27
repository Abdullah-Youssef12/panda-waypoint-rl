function options = sharedAgentOptions(options,cfg)
% Set every learner option that SAC and TD3 have in common to the same value.
s = cfg.learner;
options.DiscountFactor = s.discount;
options.MiniBatchSize = s.miniBatch;
options.NumWarmStartSteps = s.warmStart;
options.ExperienceBufferLength = s.buffer;
options.TargetSmoothFactor = s.targetSmooth;
% learnEvery steps, then batchesPerLearn mini-batches: one critic update per step when equal.
options.LearningFrequency = s.learnEvery;
options.MaxMiniBatchPerEpoch = s.batchesPerLearn;
options.NumEpoch = 1;
options.ActorOptimizerOptions.LearnRate = s.learnRate;
% The 1e-4 default weight penalty shrank TD3's actor to near zero in runs 1 and 2.
options.ActorOptimizerOptions.L2RegularizationFactor = 0;
for k = 1:numel(options.CriticOptimizerOptions)
    options.CriticOptimizerOptions(k).LearnRate = s.learnRate;
    options.CriticOptimizerOptions(k).L2RegularizationFactor = 0;
end
% Keep experience across stages. The task rules are the same in every stage.
options.ResetExperienceBufferBeforeTraining = false;
keep = options.InfoToSave;
for name = string(fieldnames(keep)).'
    keep.(name) = true;
end
options.InfoToSave = keep;
end
