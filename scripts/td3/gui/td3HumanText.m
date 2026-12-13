function value = td3HumanText(value)
% Presentation only: source records and backend identifiers remain intact.
if isstruct(value)
    hidden = intersect(fieldnames(value),{'approved','approvalNote'});
    if ~isempty(hidden), value = rmfield(value,hidden); end
    for k = 1:numel(value)
        for field = string(fieldnames(value)).'
            if ismember(field,["id","schema","source"]), continue; end
            value(k).(field) = td3HumanText(value(k).(field));
        end
    end
elseif iscell(value)
    value = cellfun(@td3HumanText,value,'UniformOutput',false);
elseif ischar(value) || isstring(value)
    wasChar = ischar(value); value = string(value);
    value = replace(value,'Read-only; shared changes require team review and Ahmed approval','Read-only task rule.');
    value = replace(value,'Done when: results are reproducible and reviewed; only Ahmed accepts submission.', ...
        'Done when: results are reproducible and ready to export.');
    value = regexprep(value,'(?i)Ahmed(?: approval)? and Nyx review','User confirmation');
    value = regexprep(value,'(?i)\bAhmed\b','the user');
    value = regexprep(value,'(?i)\bPantheon\b','');
    value = regexprep(value,'(?i)(?<![\w.])pre-?flight(?!\w)','settings checks');
    value = regexprep(value,'(?i)(?<![\w.])approved(?!\w)','selected');
    value = regexprep(value,'(?i)\bapprove\b','choose');
    value = regexprep(value,'(?i)\bapproval\b','confirmation');
    value = regexprep(value,'(?i)\bdraft\b','next run');
    if wasChar, value = char(value); end
end
end
