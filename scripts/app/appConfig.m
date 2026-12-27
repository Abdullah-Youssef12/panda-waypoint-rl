function cfg = appConfig(draft)
% Turn the app's edited settings into the configuration train_agent expects.
cfg = projectConfig;
cfg.approved = false;   % same as the original main runs, so their practice routes can be reused
for card = appSettings.'
    if card.path~="" && card.editable && isfield(draft,card.id)
        field = cellstr(split(card.path,"."));
        cfg = setfield(cfg,field{:},double(draft.(card.id)));
    end
end
end
