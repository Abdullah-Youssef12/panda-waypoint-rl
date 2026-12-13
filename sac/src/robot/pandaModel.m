function model = pandaModel(cfg)
% Load the reference Panda and define joint limits and collision exclusions.

%% Load the reference model and collect its arm limits
% The reference tree remains the authority for kinematics and collision geometry.
model.tree = loadrobot("frankaEmikaPanda",DataFormat="column");
% Add the fingertip point (Franka's panda_hand_tcp) as a fixed frame on the hand.
tcp = rigidBody(cfg.toolFrame);
setFixedTransform(tcp.Joint,trvec2tform([0 0 cfg.toolOffset]));
addBody(model.tree,tcp,"panda_hand");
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
