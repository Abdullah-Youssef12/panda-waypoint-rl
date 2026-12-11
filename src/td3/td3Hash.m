function h = td3Hash(text)
% SHA-256 of a text, as lowercase hex.
digest = java.security.MessageDigest.getInstance("SHA-256");
digest.update(typecast(uint8(unicode2native(char(text),"UTF-8")),"int8"));
h = string(lower(reshape(dec2hex(typecast(digest.digest(),"uint8"),2).',1,[])));
end
