function w=weights4(agent)
s=saveobj(agent);
w=cell(1,3);
for i=1:3
    if i==1, m=getModel(s.Actor); else, m=getModel(s.Critic(i-1)); end
    x=cellfun(@(v)double(extractdata(v(:))),m.Learnables.Value,UniformOutput=false);
    w{i}=vertcat(x{:});
end
end
