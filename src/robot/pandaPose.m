function [position,transform] = pandaPose(model,q)
transform = getTransform(model.tree,[q(:); model.gripper],model.frame);
position = transform(1:3,4);
end
