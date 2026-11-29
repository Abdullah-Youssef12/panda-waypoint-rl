function folder = runEvidence(kind,cfg,required,produce,inputs)
% Reuse intact evidence only when the configuration, source files and input files match.
% A producer is called only if no matching local run is available.
% inputs (optional) lists files from earlier runs that this producer reads, such as
% the selected scripted-cases.mat, so a replay of an older input is never reused.
if nargin<5
    inputs = strings(0);
end

%% 1. Describe the current source and look for an intact matching run
root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
source = sourceHash(root);
inputDigest = inputHash(inputs);
configuration = jsondecode(jsonencode(cfg));
folders = dir(fullfile(root,"output",kind+"-*"));
for k = numel(folders):-1:1
    candidate = fullfile(folders(k).folder,folders(k).name);
    receiptPath = fullfile(candidate,"reuse.json");
    if ~isfile(receiptPath)
        continue
    end
    try
        receipt = jsondecode(fileread(receiptPath));
        assert(all(isfield(receipt,["configuration","source","files"])))
    catch
        % A partial receipt is not evidence that a run can be reused.
        continue
    end
    % Receipts written before inputs were recorded count as "no inputs".
    savedInputs = "";
    if isfield(receipt,"inputs")
        savedInputs = string(receipt.inputs);
    end
    if ~isequaln(configuration,receipt.configuration) || string(receipt.source)~=source ...
            || savedInputs~=inputDigest || ~all(isfile(fullfile(candidate,required)))
        continue
    end
    intact = true;
    for index = 1:numel(receipt.files)
        file = receipt.files(index);
        path = fullfile(candidate,string(file.name));
        if ~isfile(path) || fileHash(path)~=string(file.sha256)
            intact = false;
            break
        end
    end
    if intact
        folder = string(candidate);
        fprintf("  Reusing %s\n",folders(k).name)
        return
    end
end

%% 2. Produce evidence and record exactly which files can be reused
folder = string(produce());
assert(all(isfile(fullfile(folder,required))),"Evidence producer omitted required files")
files = dir(fullfile(folder,"*"));
files = files(~[files.isdir] & string({files.name})~="reuse.json");
manifest = repmat(struct("name","","sha256",""),numel(files),1);
for k = 1:numel(files)
    manifest(k) = struct("name",string(files(k).name), ...
        "sha256",fileHash(fullfile(folder,files(k).name)));
end
receipt = struct("configuration",configuration,"source",sourceHash(root), ...
    "inputs",inputDigest,"files",manifest);
fid = fopen(fullfile(folder,"reuse.json"),"w");
assert(fid>=0,"Cannot save the reuse receipt")
closing = onCleanup(@()fclose(fid));
fprintf(fid,"%s\n",jsonencode(receipt,PrettyPrint=true));
end

function hash = sourceHash(root)
% Include paths as well as text, so renaming or changing a dependency invalidates reuse.
files = [dir(fullfile(root,"src","**","*.m"));dir(fullfile(root,"scripts","**","*.m")); ...
    dir(fullfile(root,"tests","*.m"));dir(fullfile(root,"config","*.m")); ...
    dir(fullfile(root,"run_all.m"));dir(fullfile(root,"startup.m")); ...
    dir(fullfile(root,"assets","franka_description","**","*"))];
files = files(~[files.isdir]);
paths = sort(string(fullfile({files.folder},{files.name})));
digest = java.security.MessageDigest.getInstance("SHA-256");
for path = paths(:)'
    relative = replace(extractAfter(path,strlength(root)+1),"\","/");
    digest.update(typecast(uint8(unicode2native(relative+newline+fileHash(path),"UTF-8")),"int8"));
    digest.update(int8(0));
end
hash = string(lower(reshape(dec2hex(typecast(digest.digest(),"uint8"),2).',1,[])));
end

function hash = inputHash(inputs)
% One digest over every input file's content; empty when the producer reads no earlier run.
hash = "";
if isempty(inputs)
    return
end
hashes = strings(numel(inputs),1);
for k = 1:numel(inputs)
    assert(isfile(inputs(k)),"Missing input file: %s",inputs(k))
    hashes(k) = fileHash(inputs(k));
end
digest = java.security.MessageDigest.getInstance("SHA-256");
digest.update(typecast(uint8(unicode2native(join(hashes,newline),"UTF-8")),"int8"));
hash = string(lower(reshape(dec2hex(typecast(digest.digest(),"uint8"),2).',1,[])));
end

function hash = fileHash(path)
% Binary hashes also protect plots and MAT files from accidental replacement.
fid = fopen(path,"rb");
assert(fid>=0,"Cannot read evidence file: %s",path)
closing = onCleanup(@()fclose(fid));
bytes = fread(fid,Inf,"*uint8");
digest = java.security.MessageDigest.getInstance("SHA-256");
digest.update(typecast(bytes,"int8"));
hash = string(lower(reshape(dec2hex(typecast(digest.digest(),"uint8"),2).',1,[])));
end
