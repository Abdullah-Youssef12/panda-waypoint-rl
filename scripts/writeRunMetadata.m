function metadata = writeRunMetadata(folder,metadata)
path = fullfile(folder,"metadata.json");
fid = fopen(path,"w","n","UTF-8");
assert(fid>=0,"Cannot write %s",path)
closing = onCleanup(@()fclose(fid));
[status,hash] = system("git -C """+fileparts(fileparts(mfilename("fullpath")))+""" rev-parse HEAD");
if status==0
    metadata.commit = strtrim(hash);
end
fprintf(fid,"%s\n",jsonencode(metadata,PrettyPrint=true));
end
