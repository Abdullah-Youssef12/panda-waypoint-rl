function [file,line,code,note] = appSettingSource(root,id)
% Find the line that sets a setting. Reading only; opening the code changes nothing.
card = appSettings; card = card([card.id]==id);
file = fullfile(root,"config","projectConfig.m"); note = "";
if card.path==""
    file = fullfile(root,"scripts","training","train_agent.m");
    token = dictionary(["method","name","mode"],["method (1,1)","makeRunFolder(","mode (1,1)"]);
    token = token(id);
else
    parts = split(card.path,".");
    if isscalar(parts), token = "cfg."+parts+" =";
    else, token = """"+parts(2)+""","; end
    if numel(parts)>1, group = "cfg."+parts(1)+" ="; end
    note = "This file holds the locked settings of the final agents. Change values in Configure instead.";
end
lines = splitlines(string(fileread(file)));
first = 1;
if card.path~="" && numel(parts)>1, first = find(contains(lines,group),1); end
line = first-1+find(contains(lines(first:end),token),1);
assert(~isempty(line),"app:source","No single line sets this value.")
code = lines(line);
end
