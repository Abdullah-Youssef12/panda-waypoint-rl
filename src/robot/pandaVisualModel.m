function visual = pandaVisualModel(model)
% Attach the imported Franka meshes while preserving reference kinematics.
% Import official Panda appearance onto the reference tree's body frames.

%% 1. Copy the reference model and replace appearance only
% A copy keeps display choices from changing collision checks in the task.
visual = copy(model.tree);
root = fileparts(fileparts(fileparts(mfilename("fullpath"))));
meshes = fullfile(root,"assets","franka_description","visual");
% Franka's standard look: white casing, dark grey fingers.
white = [0.93 0.93 0.93]; dark = [0.2 0.2 0.2];
for k = 0:7
    name = "panda_link"+k;
    if k==0
        body = visual.Base;
    else
        body = getBody(visual,name);
    end
    clearVisual(body)
    addVisual(body,"Mesh",fullfile(meshes,"link"+k+".dae"),FaceColor=white);
end
body = getBody(visual,"panda_hand");
clearVisual(body)
addVisual(body,"Mesh",fullfile(meshes,"hand.dae"),FaceColor=white);

%% 2. Mirror the right finger as specified by the source model
for name = ["panda_leftfinger","panda_rightfinger"]
    body = getBody(visual,name);
    clearVisual(body)
    pose = eye(4);
    if name=="panda_rightfinger"
        pose = axang2tform([0 0 1 pi]);
    end
    addVisual(body,"Mesh",fullfile(meshes,"finger.dae"),pose,FaceColor=dark);
end
end
