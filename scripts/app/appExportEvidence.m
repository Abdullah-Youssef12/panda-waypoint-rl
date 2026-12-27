function manifest = appExportEvidence(root,runId,destination,format,progress)
% Copy one run's saved evidence, and its tests, to a new folder outside output. Nothing is changed here.
% The original files are kept byte for byte under sources/, with a converted copy under data/.
arguments
    root (1,1) string
    runId (1,1) string
    destination (1,1) string
    format (1,1) string {mustBeMember(format,["CSV","JSON","MAT"])}
    progress = []
end
output = canonical(fullfile(root,'output'));
destination = canonical(destination);
assert(~strcmpi(destination,output) && ~startsWith(lower(destination),lower(output)+filesep), ...
    'app:exportDestination','Choose an export destination outside output.');
assert(~isfolder(destination) && ~isfile(destination),'app:exportExists','Export destination already exists. Choose a new folder.');
files = strings(0,1); evaluations = strings(0,1); skipped = strings(0,1); run = "";
if runId~="ik"
    run = canonical(fullfile(output,runId));
    assert(startsWith(lower(run),lower(output)+filesep) && isfolder(run),'app:export','Saved run is unavailable.');
    files = listed(run,["*.json","*.csv","run.mat"]);
end
detail = appData("detail",root,runId);
for key = detail.evaluationFolders.'
    folder = extractBefore(key,"|"); name = extractAfter(key,"|");
    if ~isfile(fullfile(folder,"metadata.json")), skipped(end+1) = folder+": not finished"; continue; end %#ok<AGROW>
    evaluations(end+1) = folder; %#ok<AGROW>
    files = [files; listed(folder,["*.json","episodes.csv","summary.csv","success.csv","paired.csv","cases.mat",name+"-*.csv"])]; %#ok<AGROW>
end
files = unique(files,'stable');
manifest = struct('schema','panda-app-export/1','status','partial','runId',runId,'format',format, ...
    'createdAt',string(datetime('now','Format','yyyy-MM-dd HH:mm:ss')), ...
    'sourceRoot',root,'sourceRun',run,'evaluations',evaluations,'skippedCandidates',skipped, ...
    'consistency','Per-file captured snapshot; a running worker can change files between captures.', ...
    'units','Original column names and run/evaluation configuration define units. Source bytes are retained.', ...
    'missing','JSON columns include nonfinite indices/tokens and missing-string indices; source files retain exact original values.', ...
    'checkpointRecords','Trained policies (.mat) are not copied; metadata.json in each test names the policy file and its SHA-256 when recorded.', ...
    'files',struct('source',{},'sha256',{},'bytes',{},'capturedAt',{},'original',{},'converted',{}));
mkdir(destination); writeJson(fullfile(destination,'manifest.json'),manifest);
try
    for k = 1:numel(files)
        if ~isempty(progress) && ~progress((k-1)/numel(files),files(k))
            error('app:exportCancelled','Export cancelled. Captured files remain in a partial export.');
        end
        file = canonical(files(k));
        assert(startsWith(lower(file),lower(output)+filesep),'app:exportSource','Evidence path escaped output.');
        relative = extractAfter(file,strlength(output)+1);
        original = fullfile('sources',relative); target = fullfile(destination,original);
        [parent,~,~] = fileparts(target); if ~isfolder(parent), mkdir(parent); end
        fid = fopen(file,'rb'); assert(fid>=0,'app:exportRead','Cannot read %s',file);
        closer = onCleanup(@() fclose(fid)); bytes = fread(fid,Inf,'*uint8'); clear closer;
        writeBytes(target,bytes); [~,~,extension] = fileparts(file);
        switch lower(extension)
            case '.csv', value = readtable(target,'TextType','string','VariableNamingRule','preserve');
            case '.json', value = jsondecode(fileread(target));
            case '.mat', value = load(target);
            otherwise, error('app:exportType','Unsupported evidence type.');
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

function files = listed(folder,patterns)
files = strings(0,1);
for pattern = patterns
    items = dir(fullfile(folder,pattern));
    files = [files; string(fullfile({items.folder},{items.name})).']; %#ok<AGROW>
end
end

function path = canonical(path)
path = string(java.io.File(char(path)).getCanonicalPath());
end

function writeBytes(file,bytes)
fid = fopen(file,'wb'); assert(fid>=0,'app:exportWrite','Cannot write %s',file);
closer = onCleanup(@() fclose(fid));
assert(fwrite(fid,bytes,'uint8')==numel(bytes),'app:exportWrite','Incomplete write to %s',file);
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
