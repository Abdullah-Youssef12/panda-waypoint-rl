function visual = td3GuiVisualModel(model)
% GUI-only stock mesh model, checked against the saved-task kinematic tree.
visual = loadrobot('frankaEmikaPanda','DataFormat','column');
assert(strcmp(visual.BaseName,model.tree.BaseName),'td3:VisualBase','Panda base frames differ.');
assert(isequal(joints(visual),joints(model.tree)),'td3:VisualJoints','Panda joint order differs.');
addBody(visual,copy(getBody(model.tree,model.frame)),'panda_hand');
q = homeConfiguration(model.tree);
for pose = [q,q+[0.1;-0.1;0.05;0.1;0.05;-0.1;0.1;0;0]]
    for name = ["panda_link1","panda_link7","panda_hand",string(model.frame)]
        difference = getTransform(visual,pose,name)-getTransform(model.tree,pose,name);
        assert(max(abs(difference),[],'all')<1e-10,'td3:VisualFrames','Panda body/tool frames differ.');
    end
end
end

function names = joints(tree)
names = strings(0,1);
for k = 1:numel(tree.Bodies)
    joint = tree.Bodies{k}.Joint;
    if ~strcmp(joint.Type,'fixed'), names(end+1) = string(joint.Name); end %#ok<AGROW>
end
end
