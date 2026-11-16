function model = pandaModel(cfg)
model.tree = loadrobot("frankaEmikaPanda",DataFormat="column");
model.frame = cfg.toolFrame;
model.gripper = cfg.gripper;
model.collisionSkips = cell(numel(model.tree.Bodies)+1,2);
limits = zeros(0,2);
for k = 1:numel(model.tree.Bodies)
    body = model.tree.Bodies{k};
    joint = body.Joint;
    model.collisionSkips(k,:) = {body.Name,body.Parent.Name};
    if string(joint.Type) == "revolute"
        limits(end+1,:) = joint.PositionLimits; %#ok<AGROW>
    end
end
% The collision meshes overlap across the fixed link7-link8-hand assembly.
model.collisionSkips(end,:) = {'panda_link7','panda_hand'};
assert(size(limits,1)==7 && numel(homeConfiguration(model.tree))==9, ...
    "Unexpected Panda configuration layout")
model.lower = limits(:,1);
model.upper = limits(:,2);
end
