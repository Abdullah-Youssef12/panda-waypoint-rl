function [runDir,poses] = show_robot(cfg)
% Show the imported Panda at home and the nominal task start.
arguments
    cfg (1,1) struct = projectConfig
end

%% 1. Load reference kinematics and imported appearance
model = pandaModel(cfg);
visual = pandaVisualModel(model);
home = homeConfiguration(model.tree);
configs = [home(1:7),cfg.startCenter];
% Use the actual pose names; task-start does not assert a gripper orientation.
poseNames = ["home","task-start"];
runDir = makeRunFolder("robot");
positions = zeros(2,3);

%% 2. Draw each named pose and its hand frame
for k = 1:2
    [p,t] = pandaPose(model,configs(:,k));
    positions(k,:) = p.';
    fig = figure(Visible="off",Color="white",Theme="light",Position=[100 100 760 640]);
    ax = axes(fig,Position=[0.15 0.14 0.70 0.72]);
    show(visual,[configs(:,k);model.gripper],Parent=ax,Frames="off");
    set(findobj(ax,Type="patch"),FaceAlpha=1)
    hold(ax,"on")
    for axis = 1:3
        u = 0.09*t(1:3,axis);
        colors = ["r","g","b"];
        quiver3(ax,p(1),p(2),p(3),u(1),u(2),u(3),0,Color=colors(axis),LineWidth=2);
    end
    label = [0.59; -0.27; 0.85];
    plot3(ax,[p(1) label(1)],[p(2) label(2)],[p(3) label(3)],"k:",LineWidth=1)
    text(ax,label(1),label(2),label(3),model.frame, ...
        Interpreter="none",BackgroundColor="white",Margin=3,HorizontalAlignment="center")
    titles = ["Home configuration","Task start configuration"];
    title(ax,titles(k))
    view(ax,135,22)
    xlim(ax,[-0.22 0.75])
    ylim(ax,[-0.48 0.48])
    zlim(ax,[0 0.95])
    xlabel(ax,"X (m)")
    ylabel(ax,"Y (m)")
    zlabel(ax,"Z (m)")
    print(fig,fullfile(runDir,poseNames(k)+".png"),"-dpng","-r120")
    close(fig)
end

%% 3. Save the joints and FK position beside the images
poses = table(poseNames.',repmat(model.frame,2,1), ...
    VariableNames=["Configuration","Frame"]);
poses = [poses,array2table([configs.',positions],VariableNames=[ ...
    compose("Q%dRad",1:7),"XM","YM","ZM"])];
writetable(poses,fullfile(runDir,"forward-kinematics.csv"))
disp(poses)
end
