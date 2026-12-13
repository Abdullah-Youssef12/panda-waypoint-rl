function labels = td3CheckpointLabels(ids)
% ItemsData retains the backend ID; display numbering is local to this run.
labels = strings(size(ids));
for k = 1:numel(ids)
    digits = regexp(char(ids(k)),'^ckpt-(\d+)$','tokens','once');
    steps = "Steps unavailable";
    if ~isempty(digits)
        n = str2double(digits{1});
        if n>=1000
            steps = regexprep(compose('%.3f',n/1000),'\.?0+$','')+"k steps";
        else
            steps = n+" steps";
        end
    end
    labels(k) = "#"+k+" · "+steps;
end
end
