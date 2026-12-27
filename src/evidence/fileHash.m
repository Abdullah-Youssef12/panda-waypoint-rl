function out = fileHash(file)
% Return the SHA-256 of a file as lowercase hex.
fid = fopen(file,"r");
assert(fid>=0,"Cannot read %s",file)
closing = onCleanup(@()fclose(fid));
digest = java.security.MessageDigest.getInstance("SHA-256");
digest.update(typecast(fread(fid,Inf,"*uint8"),"int8"));
out = string(lower(reshape(dec2hex(typecast(digest.digest(),"uint8"),2).',1,[])));
end
