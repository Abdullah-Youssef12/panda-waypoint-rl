function [position,transform] = pandaPose(model,q)
% Get the hand position and full transform with the fingers fixed.

%% Calculate hand FK with the fixed fingers
% Always append the fingers in the same order as the loaded reference model.
transform = getTransform(model.tree,[q(:); model.gripper],model.frame);
position = transform(1:3,4);
end
