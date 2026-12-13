function td3LightArm(ax)
% Same key and fill light on every load (Observe and Waypoints). show() lights only a fresh axes, and
% cla removes that light, so a second load showed unlit meshes as a flat grey body.
delete(findall(ax,'Type','light'));
light(ax,'Position',[1 -1 2],'Style','infinite');
light(ax,'Position',[-1 1 0.5],'Style','infinite','Color',[0.55 0.55 0.55]);
end
