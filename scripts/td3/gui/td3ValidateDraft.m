function problems = td3ValidateDraft(draft)
% Validate only the small editable draft surface; backend preflight is separate.
problems = strings(0,1);
if ~isfield(draft,'name') || strlength(strtrim(string(draft.name))) == 0 || ...
        strlength(string(draft.name)) > 48 || isempty(regexp(char(string(draft.name)),'^[a-z0-9][a-z0-9-]{0,47}$','once'))
    problems(end+1) = "Name must contain 1 to 48 lowercase letters, digits or hyphens, starting with a letter or digit.";
end
if isfield(draft,'budget') && validInteger(draft.budget,1,flintmax) && (draft.budget < 600 || draft.budget > 1e7)
    problems(end+1) = "Development budget must be 600 to 10000000 environment steps.";
end
if isfield(draft,'checkpointEvery') && validInteger(draft.checkpointEvery,1,flintmax) && draft.checkpointEvery < 100
    problems(end+1) = "Checkpoint interval must be at least 100 environment steps.";
end
if ~isfield(draft,'mode') || ~ismember(string(draft.mode),["smoke","development"])
    problems(end+1) = "Choose smoke or development; assessed runs remain gated.";
end
for field = ["budget","checkpointEvery"]
    if ~isfield(draft,field) || ~validInteger(draft.(field),1,flintmax)
        problems(end+1) = field + " must be a positive integer."; %#ok<AGROW>
    end
end
if isfield(draft,'seed') && (~validInteger(draft.seed,0,2^32-1) || draft.seed == 301)
    problems(end+1) = "Training seed must be an integer 0 to 4294967295, excluding final seed 301.";
end
if isfield(draft,'mode') && strcmp(draft.mode,'smoke') && isfield(draft,'budget') && ~isequal(draft.budget,600)
    problems(end+1) = "The backend smoke budget is fixed at 600 environment steps.";
end
if ~isfield(draft,'monitor') || ~islogical(draft.monitor) || ~isscalar(draft.monitor)
    problems(end+1) = "Monitor must be logical false or true.";
end
if isfield(draft,'traceEvery') && ~validInteger(draft.traceEvery,1,flintmax)
    problems(end+1) = "Trace interval must be a positive integer number of episodes.";
end
end

function yes = validInteger(value,low,high)
yes = isnumeric(value) && isscalar(value) && isfinite(value) && ...
    value == fix(value) && value >= low && value <= high;
end
