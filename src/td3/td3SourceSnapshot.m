function source = td3SourceSnapshot(runDir)
% Record the TD3 code and config a run starts with: a SHA-256 digest, a copy of each file under
% runDir/source/, and the git commit, status and uncommitted diff of those paths.
% runDir = "": the digest only (nothing copied, no git).
root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
files = [dir(fullfile(root,"src","td3","*.m")); dir(fullfile(root,"scripts","td3","*.m")); ...
    dir(fullfile(root,"tests","td3","*.m")); dir(fullfile(root,"config","projectConfig.m"))];
paths = sort(string(fullfile({files.folder},{files.name})));
relative = replace(extractAfter(paths,strlength(root)+1),"\","/");
digest = java.security.MessageDigest.getInstance("SHA-256");
perFile = strings(size(paths));
for k = 1:numel(paths)
    code = regexprep(fileread(paths(k)),'\r\n?','\n');
    perFile(k) = td3Hash(code);
    digest.update(typecast(uint8(unicode2native(relative(k)+newline+code,"UTF-8")),"int8"));
    digest.update(int8(0));
    if runDir~=""
        target = fullfile(runDir,"source",relative(k));
        if ~isfolder(fileparts(target)), mkdir(fileparts(target)); end
        copyfile(paths(k),target)
    end
end
source = struct("td3Digest",string(lower(reshape(dec2hex(typecast(digest.digest(),"uint8"),2).',1,[]))), ...
    "files",struct("path",cellstr(relative),"sha256",cellstr(perFile)),"gitCommit","","gitDirty",[]);
if runDir==""
    return
end
scope = '-- src/td3 scripts/td3 tests/td3 config/projectConfig.m';
[ok,head] = system(sprintf('git -C "%s" rev-parse HEAD',root));
if ok==0
    [~,status] = system(sprintf('git -C "%s" status --porcelain %s',root,scope));
    [~,diffText] = system(sprintf('git -C "%s" diff HEAD %s',root,scope));
    writelines(string(status),fullfile(runDir,"source","git-status.txt"))
    writelines(string(diffText),fullfile(runDir,"source","uncommitted.diff"))
    source.gitCommit = strtrim(string(head));
    source.gitDirty = strtrim(string(status))~="";
end
end
