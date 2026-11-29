function checkRunEvidence
% Check cache reuse and invalidation using tiny text fixtures, not robot analyses.

%% 1. Reuse the same intact fixture without calling its producer again
cfg = projectConfig;
kind = "reuse-fixture-"+string(datetime("now",Format="yyyyMMdd-HHmmss-SSS"));
calls = 0;
created = strings(0,1);
first = runEvidence(kind,cfg,"result.txt",@produce);
assert(runEvidence(kind,cfg,"result.txt",@produce)==first && calls==1)

%% 2. Reject changed settings, damaged files and changed source receipts
other = cfg;
other.workspaceSamples = cfg.workspaceSamples+1;
second = runEvidence(kind,other,"result.txt",@produce);
assert(second~=first && calls==2)
fid = fopen(fullfile(second,"result.txt"),"a");
fprintf(fid,"changed"); fclose(fid);
third = runEvidence(kind,other,"result.txt",@produce);
assert(third~=second && calls==3)
receiptPath = fullfile(third,"reuse.json");
receipt = jsondecode(fileread(receiptPath));
receipt.source = "stale-source";
fid = fopen(receiptPath,"w");
fprintf(fid,"%s",jsonencode(receipt)); fclose(fid);
fourth = runEvidence(kind,other,"result.txt",@produce);
assert(fourth~=third && calls==4)

%% 3. Keep the small fixtures under local, outside the analysis output list
root = fileparts(fileparts(mfilename("fullpath")));
archive = fullfile(root,"local","cache-test-artifacts");
if ~isfolder(archive)
    mkdir(archive)
end
for path = created(:)'
    assert(startsWith(path,fullfile(root,"output")+filesep),"Fixture escaped output root")
    [~,name] = fileparts(path);
    movefile(path,fullfile(archive,name));
end
fprintf("Cache checks passed: reuse, settings change, file damage and stale source.\n")

    function folder = produce
        calls = calls+1;
        folder = makeRunFolder(kind);
        created(end+1,1) = folder;
        fid = fopen(fullfile(folder,"result.txt"),"w");
        assert(fid>=0)
        fprintf(fid,"fixture %d",calls); fclose(fid);
    end
end
