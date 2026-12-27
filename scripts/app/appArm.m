function arm = appArm(ax,q)
% Draw the lit Franka arm in any axes, including app axes. arm.pose(q) moves it.
% Robotics Toolbox show() cannot draw into app axes in R2024b, so the meshes are read once through
% a hidden normal figure and then moved with the model's own link transforms.
persistent parts model
if isempty(parts)
    model = pandaModel(projectConfig);
    parts = readParts(model);
end
delete(findall(ax,"Type","light"));
light(ax,Position=[1 -1 2],Style="infinite");
light(ax,Position=[-1 1 0.5],Style="infinite",Color=[0.55 0.55 0.55]);
frames = gobjects(1,numel(parts));
for k = 1:numel(parts)
    frames(k) = hgtransform(ax,Tag="app-arm");
    patch(ax,Faces=parts(k).faces,Vertices=parts(k).vertices,FaceColor=parts(k).colour, ...
        EdgeColor="none",FaceLighting="gouraud",AmbientStrength=0.45,DiffuseStrength=0.65, ...
        SpecularStrength=0.15,HitTest="off",PickableParts="none",Parent=frames(k));
end
arm = struct("pose",@pose);
pose(q)

    function pose(q)
        full = [q(:);model.gripper];
        for j = 1:numel(parts)
            frames(j).Matrix = getTransform(model.tree,full,parts(j).body);
        end
    end
end

function parts = readParts(model)
folder = fullfile(fileparts(fileparts(fileparts(mfilename("fullpath")))),"assets","franka_description","visual");
white = [0.93 0.93 0.93]; dark = [0.2 0.2 0.2];
bodies = ["panda_link"+(0:7),"panda_hand","panda_leftfinger","panda_rightfinger"];
files = ["link"+(0:7),"hand","finger","finger"]+".dae";
visual = copy(model.tree);
for k = 1:numel(bodies)
    body = visual.Base;
    if k>1, body = getBody(visual,bodies(k)); end
    clearVisual(body)
    pose = eye(4);
    if bodies(k)=="panda_rightfinger", pose = axang2tform([0 0 1 pi]); end
    addVisual(body,"Mesh",fullfile(folder,files(k)),pose);
end
hidden = figure(Visible="off");
closing = onCleanup(@()close(hidden));
q = [projectConfig().startCenter;model.gripper];
show(visual,q,Parent=axes(hidden),Frames="off",PreservePlot=false);
parts = struct("body",{},"faces",{},"vertices",{},"colour",{});
for k = 1:numel(bodies)
    meshes = findall(hidden,"Type","patch","DisplayName",bodies(k)+"_mesh");
    assert(~isempty(meshes),"app:mesh","No display mesh for %s",bodies(k))
    toBody = inv(getTransform(visual,q,bodies(k)));
    colour = white;
    if contains(bodies(k),"finger"), colour = dark; end
    for mesh = meshes.'
        points = toBody*[mesh.Vertices.';ones(1,size(mesh.Vertices,1))];
        parts(end+1) = struct("body",bodies(k),"faces",mesh.Faces, ...
            "vertices",points(1:3,:).',"colour",colour); %#ok<AGROW>
    end
end
end
