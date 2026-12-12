function spec = td3RunSpec(mode,options)
% Build and validate one TD3 development run specification (see docs/td3/CONTRACT.md).
% overrides are TD3-only agent options. rewardOverrides change reward weights for this TD3 run only
% (projectConfig, the env code and SAC are untouched); task and seeds stay in projectConfig.
% variant: TD3-only training wrappers (td3Variant, run 4); struct() keeps runs 1-3 exactly as they were.
arguments
    mode (1,1) string {mustBeMember(mode,["smoke","dev"])}
    options.name (1,1) string = "baseline-defaults"
    options.budget (1,1) double = NaN
    options.checkpointEvery (1,1) double = NaN
    options.traceEvery (1,1) double = NaN
    options.monitor (1,1) logical = false
    options.overrides (1,1) struct = struct()
    options.rewardOverrides (1,1) struct = struct()
    options.variant (1,1) struct = struct()
    options.approvalNote (1,1) string = ""
    options.resumeFrom (1,1) string = ""
end
smoke = mode=="smoke";
spec = struct("schema","td3-spec/1","mode",mode,"name",options.name, ...
    "budget",pick(options.budget,600,300000),"checkpointEvery",pick(options.checkpointEvery,200,10000), ...
    "traceEvery",pick(options.traceEvery,1,20),"monitor",options.monitor, ...
    "overrides",options.overrides,"rewardOverrides",options.rewardOverrides,"variant",options.variant, ...
    "approvalNote",options.approvalNote,"resumeFrom",options.resumeFrom);

%% Validate with readable messages
assert(~isempty(regexp(spec.name,"^[a-z0-9][a-z0-9-]{0,47}$","once")), ...
    "td3:spec","Name must be 1-48 lowercase letters, digits or '-' (got '%s')",spec.name)
if smoke
    assert(spec.budget==600,"td3:spec","Smoke mode always uses 600 steps")
end
validateattributes(spec.budget,{'double'},{'scalar','integer','>=',600,'<=',1e7},"td3RunSpec","budget")
validateattributes(spec.checkpointEvery,{'double'},{'scalar','integer','>=',100},"td3RunSpec","checkpointEvery")
validateattributes(spec.traceEvery,{'double'},{'scalar','integer','>=',1},"td3RunSpec","traceEvery")
allowed = fieldnames(td3ApplyOverrides());
given = fieldnames(spec.overrides);
bad = setdiff(given,allowed);
assert(isempty(bad),"td3:spec","Unknown TD3 override(s): %s. Allowed: %s", ...
    strjoin(bad,", "),strjoin(allowed,", "))
shared = projectConfig().reward;
rewardKeys = fieldnames(spec.rewardOverrides);
bad = setdiff(rewardKeys,fieldnames(shared));
assert(isempty(bad),"td3:spec","Unknown reward weight(s): %s. Allowed: %s", ...
    strjoin(bad,", "),strjoin(fieldnames(shared),", "))
for k = 1:numel(rewardKeys)
    validateattributes(spec.rewardOverrides.(rewardKeys{k}),{'double'},{'scalar','finite','nonnegative'}, ...
        "td3RunSpec","rewardOverrides."+rewardKeys{k})
end
td3Variant(spec.variant);   % unknown fields or bad values fail here
if ~isempty(given) || ~isempty(rewardKeys) || ~isempty(fieldnames(spec.variant))
    assert(spec.name~="baseline-defaults","td3:spec", ...
        "A run with overrides, reward overrides or a variant is a named variant: choose a name other than baseline-defaults")
    assert(strlength(strtrim(spec.approvalNote))>0,"td3:spec", ...
        "Overrides need approvalNote saying who approved the change")
end

    function value = pick(given,smokeValue,devValue)
        value = given;
        if isnan(value)
            value = smokeValue*smoke + devValue*~smoke;
        end
    end
end
