function checkSavedRunReuse
% Confirm this workstation can reuse all retained runs without starting analyses.
% This local repair check expects the retained outputs; it is not a cold-checkout test.

%% 1. Require intact matching evidence for each retained kind
cfg = projectConfig;
kinds = ["robot-checks","visual-checks","agent-interfaces","validation", ...
    "workspace","robot"];
for kind = kinds
    required = "metadata.json";
    if kind=="robot"
        required = ["home.png","task-start.png","forward-kinematics.csv"];
    end
    % Fail instead of repeating a long analysis while checking the cache.
    runEvidence(kind,cfg,required,@missingSavedRun);
end
fprintf("All six saved runs match; no analysis producer was called.\n")
end

function folder = missingSavedRun %#ok<STOUT>
% Match the producer output contract so MATLAB reports the useful cache error.
error("panda:MissingSavedRun", ...
    "A saved run does not match. Inspect its reuse receipt before running analyses.")
end
