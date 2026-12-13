function runs = td3RunLabels(runs)
% Historical run numbers/names come from docs/td3/TUNING.md, rows 66-71.
known = ["td3-dev-20261212-014624-317","td3-dev-20261212-043248-131", ...
    "td3-dev-20261212-100303-651","td3-dev-20261212-165606-802","td3-dev-20261212-172907-282"];
names = ["revised reward weights","lower learning rate","actor L2 off", ...
    "five-change bundle","joint-limit barrier"];
for k = 1:numel(runs)
    record = struct(); file = fullfile(runs(k).folder,'run.json');
    if isfile(file)
        try
            record = jsondecode(fileread(file));
        catch
            % A new record can still be incomplete.
        end
    end
    if isfield(record,'mode'), runs(k).mode = char(string(record.mode)); end
    stamp = regexp(runs(k).id,'\d{8}-\d{6}-\d{3}$','match','once');
    date = "Date unavailable";
    if ~isempty(stamp)
        date = string(datetime(stamp(1:15),'InputFormat','yyyyMMdd-HHmmss','Format','d MMM HH:mm','Locale','en_GB'));
    end
    number = find(known==string(runs(k).id),1);
    if ~isempty(number)
        runs(k).label = char("Run "+number+" · "+date+" · "+names(number));
    elseif string(runs(k).id)=="td3-dev-20261213-035345-755"   % run 5 resumed from its 200,360-step checkpoint
        runs(k).label = char("Run 5, continued to 300k · "+date+" · joint-limit barrier");
    else
        title = "Saved run";
        if strcmp(runs(k).mode,'smoke'), title = "Smoke test";
        elseif strcmp(runs(k).mode,'dev'), title = "Development"; end
        name = "Unnamed";
        if isfield(record,'name'), name = replace(string(record.name),'-',' '); end
        runs(k).label = char(title+" · "+date+" · "+td3HumanText(name));
    end
end
% Folder timestamps define the existing order, including records still being written.
[~,order] = sort(string({runs.id})); % Sort by timestamp, independent of smoke/dev prefix.
stamps = regexp({runs.id},'\d{8}-\d{6}-\d{3}$','match','once');
if all(~cellfun(@isempty,stamps)), [~,order] = sort(string(stamps),'descend'); end
runs = runs(order);
labels = string({runs.label});
for k = 1:numel(runs)
    duplicate = sum(labels(1:k)==labels(k));
    if duplicate>1, runs(k).label = char(labels(k)+" ("+duplicate+")"); end
end
end
