function [cloud,box] = plotWorkspaceSamples(ax,samples,cfg)
% Plot saved safe samples and the task box without running workspace analysis.
% Adapted from my earlier ahmed-2114/doritos_vs project at f65422e5bdbe:
% delta_workspace: transparent scatter, parula, equal axes and 45/25 view.
% delta_manipulability_space/scatter_metric: colour points by manipulability.

%% 1. Keep the Panda metric and metres, using the Doritos plotting approach
safe = samples(logical(samples.safe),:);
cloud = scatter3(ax,safe.X,safe.Y,safe.Z,12,safe.manipulability,"filled", ...
    MarkerFaceAlpha=0.25,MarkerEdgeAlpha=0.25);
hold(ax,"on")
colormap(ax,"parula")
axis(ax,"equal"); grid(ax,"on"); view(ax,45,25)
xlabel(ax,"X (m)"); ylabel(ax,"Y (m)"); zlabel(ax,"Z (m)")

%% 2. Draw the task bounds as twelve edges, not a reachability boundary
lo = cfg.workspaceMin; hi = cfg.workspaceMax;
vertices = [lo';hi(1) lo(2) lo(3);hi(1) hi(2) lo(3);lo(1) hi(2) lo(3); ...
    lo(1) lo(2) hi(3);hi(1) lo(2) hi(3);hi';lo(1) hi(2) hi(3)];
edges = [1 2;2 3;3 4;4 1;5 6;6 7;7 8;8 5;1 5;2 6;3 7;4 8];
box = gobjects(size(edges,1),1);
for k = 1:size(edges,1)
    ends = vertices(edges(k,:),:);
    box(k) = plot3(ax,ends(:,1),ends(:,2),ends(:,3),"-", ...
        Color=[0.35 0.38 0.42],LineWidth=0.8);
end
end
