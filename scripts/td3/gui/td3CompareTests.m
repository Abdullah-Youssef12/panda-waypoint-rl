function result = td3CompareTests(folderA,folderB)
% Compare explicitly selected saved tests; a seed alone never proves a match.
result = struct('rows',{{}},'matched',false,'note',"Choose one saved frozen test for each run.");
if strlength(string(folderA))==0 || strlength(string(folderB))==0, return; end
try
    [a,ra,ga,ca] = readTest(folderA); [b,rb,gb,cb] = readTest(folderB);
    result.rows = {'Success rate',score(ra),score(rb); ...
        'Targets completed',targets(ra),targets(rb); ...
        'Failures by recorded type',failures(ra),failures(rb); ...
        'Median final target error (m)',num(median(ra.FinalErrorM,'omitnan')),num(median(rb.FinalErrorM,'omitnan'))};
    result.matched = a.seed==b.seed && a.seed~=301 && ...
        contains(string(a.policy),'greedy') && contains(string(b.policy),'greedy') && ...
        height(ra)==a.cases && height(rb)==b.cases && a.cases==b.cases && ...
        numel(unique(ra.CaseId))==height(ra) && numel(unique(rb.CaseId))==height(rb) && ...
        isequal(sort(string(ra.CaseId)),sort(string(rb.CaseId))) && ...
        isequaln(ga,gb) && isequaln(ca,cb) && strcmp(a.sharedSource,b.sharedSource);
    % Training identities may differ (that is the comparison); the evaluator code must be the same.
    ea = evaluator(a); eb = evaluator(b); sameEvaluator = ea~="" && ea==eb;
    label = "[!] Unmatched or unverified tests; interpret each result separately.";
    if result.matched && ~sameEvaluator
        label = "[!] Same saved cases, but the evaluator code differs or is not recorded: runtime equivalence unverified.";
    elseif result.matched
        label = "[i] Matched saved case IDs, geometry, evaluation budget/configuration, shared source and evaluator code.";
    end
    result.matched = result.matched && sameEvaluator;
    result.note = [label; identity("A",a,ca); identity("B",b,cb); ...
        "Case set: "+strjoin(sort(string(ra.CaseId)),", "); ...
        "Success denominator: all recorded TD3 cases. Targets denominator: four targets per full-route test case. Training attempts are excluded."];
catch err
    result.note = "[!] Saved test comparison unavailable: "+string(err.message);
end
end

function [info,rows,geometry,cfg] = readTest(folder)
info = jsondecode(fileread(fullfile(folder,'eval.json')));
assert(strcmp(info.schema,'td3-eval/1') && info.seed~=301,'td3:CompareSeed','Only saved development tests may be compared.');
rows = readtable(fullfile(folder,'episodes.csv'),'TextType','string');
if ismember('Controller',rows.Properties.VariableNames), rows = rows(rows.Controller=="TD3",:); end
required = {'CaseId','Success','Waypoints','Termination','FinalErrorM'};
assert(all(ismember(required,rows.Properties.VariableNames)) && height(rows)>0,'td3:CompareRows','Incomplete saved case results.');
assert(all(isfinite(rows.Success) & ismember(rows.Success,[0 1])) && all(isfinite(rows.Waypoints)), ...
    'td3:CompareRows','Missing success/target counts.');
assert(all(rows.Waypoints>=0 & rows.Waypoints<=4 & rows.Waypoints==fix(rows.Waypoints)) && ...
    ~any(ismissing(rows.CaseId) | ismissing(rows.Termination)), ...
    'td3:CompareRows','Missing case/outcome identity or invalid full-route target counts.');
saved = load(fullfile(folder,'cases.mat'),'cases','cfg'); geometry = saved.cases; cfg = saved.cfg;
end

function text = score(rows)
text = char(compose('%.1f%% (%d/%d)',100*mean(rows.Success),sum(rows.Success),height(rows)));
end

function text = targets(rows)
text = char(compose('%g / %d',sum(rows.Waypoints),4*height(rows)));
end

function text = failures(rows)
outcomes = string(rows.Termination(rows.Success==0)); kinds = unique(outcomes,'stable');
parts = strings(0,1);
for kind = kinds.', parts(end+1) = kind+": "+sum(outcomes==kind); end %#ok<AGROW>
text = '0'; if ~isempty(parts), text = char(strjoin(parts,', ')); end
end

function text = num(value)
text = 'Unavailable'; if isfinite(value), text = sprintf('%.5g',value); end
end

function text = identity(label,info,cfg)
checkpoint = string(info.checkpoint); if checkpoint=="", checkpoint = "policy.mat"; end
budget = "Unavailable"; if isfield(cfg,'maxSteps'), budget = string(cfg.maxSteps)+" steps/case"; end
text = label+": "+string(info.runId)+" / "+checkpoint+" | seed "+info.seed+" | evaluation budget "+budget;
digest = evaluator(info); shown = "not recorded"; if digest~="", shown = extractBefore(digest+"        ",9); end
text = text+" | evaluator code "+shown;
if isfield(info,'identity') && isfield(info.identity,'td3CodeChanged') && info.identity.td3CodeChanged
    text = text+" | TD3 code changed since training";
end
end

function digest = evaluator(info)
digest = "";
if isfield(info,'identity') && isfield(info.identity,'currentTd3Digest'), digest = string(info.identity.currentTd3Digest); end
end
