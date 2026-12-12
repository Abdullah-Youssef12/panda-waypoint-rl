function td3_style(fig,desired)
% Native light surfaces and type sizes shared by the dashboard and saved replay.
fig.Theme = 'light'; fig.Color = [0.98 0.98 0.99];
screen = get(groot,'MonitorPositions'); screen = screen(1,:);
sizePixels = min(desired(3:4),screen(3:4)-48);
origin = max(screen(1:2)+24,min(desired(1:2),screen(1:2)+screen(3:4)-24-sizePixels));
fig.Position = [origin sizePixels];
for control = findall(fig).'
    if isprop(control,'FontName') && ~strcmp(control.FontName,'Consolas')
        control.FontName = 'Segoe UI';
    end
    if isa(control,'matlab.ui.container.GridLayout')
        if control.RowSpacing==10, control.RowSpacing = 8; end
        if control.ColumnSpacing==10, control.ColumnSpacing = 8; end
    elseif isa(control,'matlab.ui.control.Table')
        control.BackgroundColor = [1 1 1;0.96 0.97 0.98]; control.ForegroundColor = [0.18 0.18 0.18];
        control.FontSize = 12;
    elseif isa(control,'matlab.ui.control.TextArea')
        control.BackgroundColor = [1 1 1];
        if strcmp(control.FontName,'Consolas'), control.BackgroundColor = [0.96 0.97 0.98]; end
        control.FontColor = [0.18 0.18 0.18];
    elseif isa(control,'matlab.ui.control.UIAxes')
        control.Color = [1 1 1]; control.Box = 'on'; control.FontSize = 11;
        control.XGrid = 'on'; control.YGrid = 'on'; control.ZGrid = 'on';
    elseif isa(control,'matlab.ui.container.Panel')
        control.FontSize = 12; control.FontWeight = 'bold';
    elseif isa(control,'matlab.ui.control.Button')
        color = [];
        if any(strcmp(control.Text,{'Check draft + preflight','Load saved trace','Play'})), color = [0.12 0.48 0.84]; end
        if any(strcmp(control.Text,{'Start development / smoke','Evaluate development cases'})), color = [0.10 0.58 0.30]; end
        if strcmp(control.Text,'Request safe stop'), color = [0.72 0.24 0.24]; end
        if any(strcmp(control.Text,{'Load preset','Prepare checkpoint continuation','Copy full spec to fresh draft'})), color = [0.48 0.32 0.76]; end
        if ~isempty(color), control.BackgroundColor = color; control.FontColor = [1 1 1]; control.FontWeight = 'bold'; end
    end
end
end
