function v = td3Weights(agent)
% All actor and critic learnables of a TD3 agent as one double column, for exact comparisons.
parts = [{getActor(agent)}, num2cell(getCritic(agent))];
v = [];
for p = parts
    c = getLearnableParameters(p{1});
    for k = 1:numel(c)
        x = c{k};
        if isa(x,"dlarray"), x = extractdata(x); end
        v = [v; double(gather(x(:)))]; %#ok<AGROW>
    end
end
end
