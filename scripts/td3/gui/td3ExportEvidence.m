function manifest = td3ExportEvidence(root,runId,destination,format,progress)
% A read-only evidence snapshot. New destination only; failures remain marked partial.
arguments
    root (1,1) string
    runId (1,1) string
    destination (1,1) string
    format (1,1) string {mustBeMember(format,["CSV","JSON","MAT"])}
    progress = []
end
assert(~isempty(regexp(runId,'^td3-(dev|smoke)-\d{8}-\d{6}-\d{3}$','once')), ...
    'td3:ExportRun','Select an identified saved TD3 run.');
output = canonical(fullfile(root,'output')); run = canonical(fullfile(output,runId));
assert(startsWith(lower(run),lower(output)+filesep) && isfolder(run),'td3:ExportSource','Saved run is unavailable.');
destination = canonical(destination);
assert(~strcmpi(destination,output) && ~startsWith(lower(destination),lower(output)+filesep), ...
    'td3:ExportDestination','Choose an export destination outside output.');
assert(~isfolder(destination) && ~isfile(destination),'td3:ExportExists','Export destination already exists. Choose a new folder.');
record = jsondecode(fileread(fullfile(run,'run.json')));
assert(strcmp(record.schema,'td3-run/1') && strcmp(record.runId,runId),'td3:ExportSchema','Saved run identity differs.');
files = evidenceFiles(run); evaluations = strings(0,1); skipped = strings(0,1);
candidates = [dir(fullfile(output,'td3-eval-*')); dir(fullfile(run,'evaluations','*'))];
for k = 1:numel(candidates)
    folder = string(fullfile(candidates(k).folder,candidates(k).name));
    if ~isfile(fullfile(folder,'eval.json')), continue; end
    try
        info = jsondecode(fileread(fullfile(folder,'eval.json')));
    catch
        skipped(end+1) = folder+": unreadable eval.json"; %#ok<AGROW>
        continue;
    end
    if ~isfield(info,'runId') || ~strcmp(info.runId,runId), continue; end
    if ~isfield(info,'schema') || ~strcmp(info.schema,'td3-eval/1') || ...
            ~isfield(info,'seed') || ~isnumeric(info.seed) || ~isscalar(info.seed) || ~isfinite(info.seed)
        skipped(end+1) = folder+": unverified evaluation schema/seed"; %#ok<AGROW>
        continue;
    end
    if info.seed==301, continue; end
    assert(startsWith(lower(canonical(folder)),lower(output)+filesep),'td3:ExportSource','Evaluation is outside output.');
    evaluations(end+1) = folder; %#ok<AGROW>
    files = [files; evidenceFiles(folder)]; %#ok<AGROW>
end
files = unique(files,'stable');
manifest = struct('schema','td3-gui-export/1','status','partial','runId',runId,'format',format, ...
    'createdAt',string(datetime('now','Format','yyyy-MM-dd HH:mm:ss')), ...
    'sourceRoot',root,'sourceRun',run,'evaluations',evaluations,'skippedCandidates',skipped, ...
    'consistency','Per-file captured snapshot; a running worker can change files between captures.', ...
    'units','Original column names and run/evaluation configuration define units. Source bytes are retained.', ...
    'missing','JSON columns include nonfinite indices/tokens and missing-string indices; source files retain exact original values.', ...
    'checkpointRecords','Checkpoint JSON records included; model/buffer weight binaries are referenced by the original records.', ...
    'files',struct('source',{},'sha256',{},'bytes',{},'capturedAt',{},'original',{},'converted',{}));
mkdir(destination); writeJson(fullfile(destination,'manifest.json'),manifest);
try
    for k = 1:numel(files)
        if ~isempty(progress) && ~progress((k-1)/numel(files),files(k))
            error('td3:ExportCancelled','Export cancelled. Captured files remain in a partial export.');
        end
        file = canonical(files(k));
        assert(startsWith(lower(file),lower(output)+filesep),'td3:ExportSource','Evidence path escaped output.');
        relative = extractAfter(file,strlength(output)+1);
        original = fullfile('sources',relative); target = fullfile(destination,original);
        [parent,~,~] = fileparts(target); if ~isfolder(parent), mkdir(parent); end
        fid = fopen(file,'rb'); assert(fid>=0,'td3:ExportRead','Cannot read %s',file);
        closer = onCleanup(@() fclose(fid)); bytes = fread(fid,Inf,'*uint8'); clear closer;
        writeBytes(target,bytes); [~,~,extension] = fileparts(file);
        switch lower(extension)
            case '.csv', value = readtable(target,'TextType','string','VariableNamingRule','preserve');
            case '.json', value = jsondecode(fileread(target));
            case '.mat', value = load(target);
            otherwise, error('td3:ExportType','Unsupported evidence type.');
        end
        converted = fullfile('data',relative+"."+lower(format)); path = fullfile(destination,converted);
        parent = fileparts(path); if ~isfolder(parent), mkdir(parent); end
        switch format
            case "CSV"
                if istable(value)
                    % Byte-identical CSV keeps IDs, missing values and original numeric precision.
                    writeBytes(path,bytes);
                else
                    rows = flatten(value,"");
                    writetable(cell2table(rows,'VariableNames',{'Path','MATLABType','Size','JSONValue'}),path);
                end
            case "JSON"
                if istable(value), value = tableColumns(value); end
                writeJson(path,struct('source',relative,'data',value));
            case "MAT"
                evidence = struct('source',relative,'data',value);
                save(path,'evidence','-v7.3');
        end
        digest = java.security.MessageDigest.getInstance('SHA-256'); digest.update(typecast(bytes,'int8'));
        hash = lower(reshape(dec2hex(typecast(digest.digest(),'uint8'),2).',1,[]));
        manifest.files(end+1) = struct('source',relative,'sha256',hash,'bytes',numel(bytes), ...
            'capturedAt',string(datetime('now','Format','yyyy-MM-dd HH:mm:ss.SSS')), ...
            'original',original,'converted',converted);
    end
    manifest.status = 'complete'; writeJson(fullfile(destination,'manifest.json'),manifest);
catch err
    manifest.status = 'partial'; manifest.error = string(err.message);
    writeJson(fullfile(destination,'manifest.json'),manifest); rethrow(err);
end
end

function files = evidenceFiles(folder)
% Only saved configuration, telemetry, test/trace data and checkpoint records.
items = [dir(fullfile(folder,'*.json')); dir(fullfile(folder,'*.csv')); ...
    dir(fullfile(folder,'traces','**','*.csv')); dir(fullfile(folder,'traces','**','*.json')); ...
    dir(fullfile(folder,'checkpoints','**','*.json'))];
for name = ["spec.mat","cases.mat"]
    item = dir(fullfile(folder,name)); items = [items; item]; %#ok<AGROW>
end
items = items(~[items.isdir]); files = strings(numel(items),1);
for k = 1:numel(items), files(k) = string(fullfile(items(k).folder,items(k).name)); end
end

function path = canonical(path)
path = string(java.io.File(char(path)).getCanonicalPath());
end

function writeBytes(file,bytes)
fid = fopen(file,'wb'); assert(fid>=0,'td3:ExportWrite','Cannot write %s',file);
closer = onCleanup(@() fclose(fid));
assert(fwrite(fid,bytes,'uint8')==numel(bytes),'td3:ExportWrite','Incomplete write to %s',file);
end

function writeJson(file,value)
writeBytes(file,unicode2native(jsonencode(value,'PrettyPrint',true),'UTF-8'));
end

function columns = tableColumns(rows)
columns = struct('name',{},'type',{},'size',{},'values',{},'nonfiniteIndices',{},'nonfiniteTokens',{},'missingIndices',{});
for name = string(rows.Properties.VariableNames)
    value = rows.(name); indices = []; tokens = strings(0,1); missing = [];
    if isnumeric(value)
        indices = find(~isfinite(value)); tokens = compose("%g",double(value(indices))); % string(NaN) is <missing>
    elseif isstring(value)
        missing = find(ismissing(value));
    end
    columns(end+1) = struct('name',name,'type',class(value),'size',size(value),'values',value, ...
        'nonfiniteIndices',indices,'nonfiniteTokens',tokens,'missingIndices',missing); %#ok<AGROW>
end
end

function rows = flatten(value,prefix)
rows = cell(0,4);
if isstruct(value) && isscalar(value) && ~isempty(fieldnames(value))
    for key = string(fieldnames(value)).'
        path = key; if prefix~="", path = prefix+"."+key; end
        rows = [rows; flatten(value.(key),path)]; %#ok<AGROW>
    end
else
    rows = {char(prefix),class(value),mat2str(size(value)),jsonencode(value)};
end
end
