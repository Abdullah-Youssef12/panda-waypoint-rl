function s = td3OptionStruct(o)
% Turn an options object (and nested option objects) into a plain struct for JSON.
s = struct();
for p = string(properties(o)).'
    v = o.(p);
    if isobject(v) && ~isstring(v)
        s.(p) = td3OptionStruct(v);
        s.(p).class = class(v);
    else
        s.(p) = v;
    end
end
end
