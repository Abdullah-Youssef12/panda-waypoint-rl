function metadata = writeRunMetadata(folder,metadata)
% Save configuration and source provenance beside each run.

%% Record the run and its source revision
path = fullfile(folder,"metadata.json");
fid = fopen(path,"w","n","UTF-8");
assert(fid>=0,"Cannot write %s",path)
closing = onCleanup(@()fclose(fid));
[status,hash] = system("git -C """+fileparts(fileparts(fileparts(mfilename("fullpath"))))+""" rev-parse HEAD");
if status==0
    metadata.commit = strtrim(hash);
end
% A commit alone is insufficient when locally edited files produced the result.
[~,dirty] = system("git -C """+fileparts(fileparts(fileparts(mfilename("fullpath"))))+""" status --porcelain");
metadata.workingTreeChanges = strtrim(dirty);
metadata.sharedSource = sharedSourceFingerprint;
fprintf(fid,"%s\n",jsonencode(metadata,PrettyPrint=true));
end
