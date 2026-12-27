function export_showcase(part)
% Write the web showcase data from the frozen results. Reads only; nothing is trained or re-tested.
% The final seed-301 routes are copied from their saved traces and are never run again.
% part: "runs" (recorded and learning runs), "robot" (geometry, networks), "training" (every practice
% attempt, selection scores, settings), "tests" (step-by-step values and full result tables),
% "stages" (the networks saved along the way), "checks" or "appchecks" (cases for the page's tests).
arguments
    part (1,1) string {mustBeMember(part,["runs","robot","training","tests","stages","checks","appchecks"])}
end
root = string(fileparts(fileparts(fileparts(mfilename("fullpath")))));
output = fullfile(root,"output");
cfg = projectConfig;
model = pandaModel(cfg);
freeze = jsondecode(fileread(fullfile(output,"freeze.json")));
agents = struct("name",{"SAC","TD3"}, ...
    "run",{"sac-main-401-20261227-132103-800","td3-main-401-20261227-132103-808"}, ...
    "file",{"policy-280097.mat","policy-300000.mat"});
finalFolder = fullfile(output,"final-20261227-184837-446");
devFolder = fullfile(output,"tuning-20261227-163319-198");
target = fullfile(root,"showcase","src","data");
assert(freeze.source==sharedSourceFingerprint,"The shared source changed after the freeze")
for k = 1:2
    agents(k).path = fullfile(output,agents(k).run,"policies",agents(k).file);
    assert(freeze.(lower(agents(k).name))==fileHash(agents(k).path),"The frozen policy file changed")
end

switch part
    case "runs"
        results = readtable(fullfile(finalFolder,"episodes.csv"),TextType="string");
        saved = load(fullfile(finalFolder,"cases.mat"),"cases");
        assert(height(results)==90 && numel(saved.cases)==30,"The final test is incomplete")
        out.routes = arrayfun(@(c)struct("id",c.id,"q0",c.q0.',"targets",c.targets.'),saved.cases(:));
        out.results = table2struct(results(:,["Controller","CaseId","Success","Waypoints","Termination", ...
            "FinalErrorM","MeanErrorM","JointLimit","Collision","SquaredActionChangeRad2", ...
            "SimulatedSeconds","DecisionMs"]));
        out.success = table2struct(readtable(fullfile(finalFolder,"success.csv"),TextType="string"));
        out.paired = table2struct(readtable(fullfile(finalFolder,"paired.csv"),TextType="string"));
        out.runs = cell(90,1);
        for k = 1:90
            id = results.Controller(k)+"-"+results.CaseId(k);
            out.runs{k} = compactRun(readtable(fullfile(finalFolder,id+".csv")),results.Controller(k),results.CaseId(k));
        end
        write("final.json",out)

        % Learning story: the same development route, run by policies saved along the way.
        dev = load(fullfile(devFolder,"cases.mat"),"cases");
        route = dev.cases(string({dev.cases.id})=="201-002");
        steps = [1 3 6 9 12 15 20 25 30]*1e4;
        learning = struct("route",struct("id",route.id,"q0",route.q0.',"targets",route.targets.'),"runs",{{}});
        for a = agents
            files = dir(fullfile(output,a.run,"policies","policy-*.mat"));
            at = str2double(extractBetween({files.name},"policy-",".mat"));
            wanted = steps;
            if a.name=="SAC", wanted(end) = 280097; end   % the frozen policy
            for s = wanted
                [~,j] = min(abs(at-s));
                policy = load(fullfile(files(j).folder,files(j).name),"policy","globalStep");
                [row,trace] = rolloutCase(frozenController(policy.policy,cfg),model,cfg,route);
                run = compactRun(trace,a.name,route.id);
                run.step = policy.globalStep; run.outcome = row.Termination; run.held = row.Waypoints;
                run.finalErrorM = row.FinalErrorM; run.seconds = row.SimulatedSeconds;
                run.stage = 1+(run.step>60000)+(run.step>150000);
                learning.runs{end+1} = run;
                fprintf("%s %d: %s, %d held, %.0f mm\n",a.name,run.step,run.outcome,run.held,1000*run.finalErrorM)
            end
        end
        write("learning.json",learning)

    case "robot"
        out.bodies = struct("name",{},"parent",{},"type",{},"axis",{},"before",{},"after",{},"hull",{});
        out.bodies(1) = struct("name",model.tree.Base.Name,"parent","","type","fixed","axis",[0 0 1], ...
            "before",eye(4),"after",eye(4),"hull",hull(model.tree.Base));
        for k = 1:numel(model.tree.Bodies)
            b = model.tree.Bodies{k}; axis = b.Joint.JointAxis;
            if any(isnan(axis)), axis = [0 0 1]; end
            out.bodies(end+1) = struct("name",b.Name,"parent",b.Parent.Name,"type",string(b.Joint.Type), ...
                "axis",axis,"before",b.Joint.JointToParentTransform,"after",b.Joint.ChildToJointTransform,"hull",hull(b));
        end
        out.skips = join(string(model.collisionSkips),"|");
        out.lower = model.lower; out.upper = model.upper; out.toolFrame = model.frame;
        keep = ["dt","positionTolerance","holdSteps","maxSteps","clockFloor","startCenter","gripper", ...
            "workspaceMin","workspaceMax","segmentRange","maxIncrement","budget"];
        for name = keep, out.cfg.(name) = cfg.(name); end
        for a = agents
            s = load(a.path,"policy"); net = getModel(actorOf(s.policy)); w = getLearnableParameters(s.policy);
            input = net.Layers(1);
            n = struct("mean",double(input.Mean),"scale",double(input.StandardDeviation),"leak",0.01);
            % Row-major weights; SAC's std head is not used by the greedy action.
            for j = 1:3
                n.weights{j} = reshape(double(w{2*j-1}).',1,[]); n.bias{j} = double(w{2*j}).';
            end
            out.networks.(a.name) = n;
        end
        out.source = struct("shared",freeze.source,"SAC",freeze.sac,"TD3",freeze.td3);
        write("robot.json",out)

    case "checks"
        rng(464301,"twister")
        low = model.lower; high = model.upper;
        q = low+(high-low).*rand(7,1000); xyz = zeros(3,1000);
        for k = 1:1000, xyz(:,k) = pandaPose(model,q(:,k)); end
        out.pose = struct("q",q.',"xyz",xyz.');
        obs = [q; 0.4*rand(3,1000)-0.2; randi(4,1,1000); rand(1,1000); 0.75+0.25*rand(1,1000); 0.02*rand(7,1000)-0.01];
        out.network.obs = obs.';
        for a = agents
            s = load(a.path,"policy"); control = frozenController(s.policy,cfg); act = zeros(7,1000);
            for k = 1:1000, act(:,k) = control(obs(:,k),[]); end
            out.network.(a.name) = act.';
        end
        % Collision: 1,600 random poses, then pairs either side of first contact, about 0.001 rad apart.
        qc = low+(high-low).*rand(7,1600); hit = false(1,1600);
        for k = 1:1600, hit(k) = pandaSafety(model,qc(:,k))=="self_collision"; end
        free = find(~hit); touching = find(hit); edge = zeros(7,0); edgeHit = false(1,0);
        for k = 1:300
            a = qc(:,free(randi(numel(free)))); b = qc(:,touching(randi(numel(touching))));
            while norm(b-a)>1e-3
                mid = (a+b)/2;
                if pandaSafety(model,mid)=="self_collision", b = mid; else, a = mid; end
            end
            edge = [edge a b]; edgeHit = [edgeHit false true]; %#ok<AGROW>
        end
        out.collision = struct("q",[qc edge].',"hit",[hit edgeHit],"random",1600);
        fprintf("collision checks: %d hits of %d random, %d near contact\n",sum(hit),1600,numel(edgeHit))
        dev = load(fullfile(devFolder,"cases.mat"),"cases");
        rows = readtable(fullfile(devFolder,"episodes.csv"),TextType="string");
        out.runs = {};
        for a = agents
            for c = dev.cases(:).'
                t = readtable(fullfile(devFolder,a.name+"-"+c.id+".csv"));
                r = rows(rows.Controller==a.name & rows.CaseId==c.id,:);
                out.runs{end+1} = struct("controller",a.name,"id",c.id,"q0",c.q0.',"targets",c.targets.', ...
                    "outcome",r.Termination,"held",r.Waypoints,"q",t{:,compose("Q%d",1:7)},"xyz",t{:,["X","Y","Z"]});
            end
        end
        target = fullfile(root,"showcase","tests");
        write("matlab-checks.json",out)

    case "training"
        % Raw CSV text, so the page draws, tabulates and offers exactly what the trainer saved.
        for a = agents
            folder = fullfile(output,a.run);
            m = load(fullfile(folder,"run.mat"),"metadata").metadata;
            r = struct("run",a.run,"episodes",fileread(fullfile(folder,"episodes.csv")), ...
                "scores",fileread(fullfile(folder,"selection-scores.csv")),"chosen",a.file, ...
                "trainingSeconds",m.trainingSeconds,"policies",numel(dir(fullfile(folder,"policies","policy-*.mat"))));
            out.runs.(a.name) = r;
            detail.(a.name) = appData("detail",root,a.run);
        end
        out.settings = {};
        for card = appSettings.'
            if card.path=="", continue; end
            [file,line,code] = appSettingSource(root,card.id);
            out.settings{end+1} = struct("id",card.id,"label",card.label,"units",card.units,"only",card.only, ...
                "meaning",card.meaning,"why",card.why,"SAC",value(detail.SAC,card.id),"TD3",value(detail.TD3,card.id), ...
                "file",erase(replace(string(file),"\","/"),replace(root,"\","/")+"/"),"line",line,"code",strip(string(code)));
        end
        out.reward = cfg.reward; out.learner = cfg.learner; out.sac = cfg.sac; out.td3 = cfg.td3;
        out.curriculum = struct("legs",cfg.curriculumLegs,"starts",cfg.startShares,"steps",cfg.stageShares*cfg.budget, ...
            "routes",cfg.bankSizes,"seeds",cfg.trainSeeds);
        out.shared = freeze.source; out.policy = struct("SAC",freeze.sac,"TD3",freeze.td3);
        write("training.json",out)

    case "tests"
        names = ["final","development"]; folders = [finalFolder,devFolder];
        for k = 1:2
            info = appTestInfo(folders(k));
            saved = load(fullfile(folders(k),"cases.mat"),"cases");
            t = struct("label",info.label,"seed",info.seed,"shared",info.sharedSource, ...
                "episodes",fileread(fullfile(folders(k),"episodes.csv")),"steps",{{}});
            rows = readtable(fullfile(folders(k),"episodes.csv"),TextType="string");
            for j = 1:height(rows)
                trace = readtable(fullfile(folders(k),rows.Controller(j)+"-"+rows.CaseId(j)+".csv"));
                t.steps{end+1} = stepValues(trace,rows.Controller(j),rows.CaseId(j));
            end
            if names(k)=="development"
                t.routes = arrayfun(@(c)struct("id",c.id,"q0",c.q0.',"targets",c.targets.'),saved.cases(:));
                t.runs = cellfun(@(x)compactRun(readtable(fullfile(devFolder,x.controller+"-"+x.route+".csv")), ...
                    x.controller,x.route),t.steps,UniformOutput=false);
            end
            out.(names(k)) = t;
        end
        write("tests.json",out)

    case "stages"
        learning = jsondecode(fileread(fullfile(target,"learning.json")));
        runs = learning.runs; if isstruct(runs), runs = num2cell(runs); end
        for k = 1:numel(runs)
            a = agents([agents.name]==string(runs{k}.controller));
            s = load(stageFile(output,a,runs{k}.step),"policy"); w = getLearnableParameters(s.policy);
            n = struct("controller",a.name,"step",runs{k}.step,"weights",{cell(1,3)},"bias",{cell(1,3)});
            for j = 1:3
                n.weights{j} = pack(reshape(w{2*j-1}.',1,[])); n.bias{j} = pack(w{2*j});
            end
            out{k} = n; %#ok<AGROW>
        end
        write("stages.json",out)

    case "appchecks"
        % What the MATLAB app itself shows, for comparison with the page.
        for a = agents
            g = appTrainData(appData("detail",root,a.run)).graphs;
            out.graphs.(a.name) = arrayfun(@(x)struct("name",x.name,"x",x.x.',"y",x.y.',"labels",x.labels),g(:),UniformOutput=false);
        end
        pairs = {finalFolder+"|SAC",finalFolder+"|TD3";finalFolder+"|SAC",finalFolder+"|IK";finalFolder+"|TD3",finalFolder+"|IK"; ...
            devFolder+"|SAC",devFolder+"|TD3";devFolder+"|TD3",devFolder+"|IK";finalFolder+"|SAC",devFolder+"|SAC"};
        out.compare = cell(1,height(pairs));
        for k = 1:height(pairs)
            r = appCompareTests(pairs{k,1},pairs{k,2});
            place = @(p)struct("test",erase(extractBefore(p,"-2"),extractBefore(p,strlength(output)+2)),"method",extractAfter(p,"|"));
            out.compare{k} = struct("a",place(pairs{k,1}),"b",place(pairs{k,2}),"matched",r.matched,"note",r.note, ...
                "rows",{cellfun(@string,r.rows,UniformOutput=false)});
        end
        rng(464302,"twister")
        obs = [model.lower+(model.upper-model.lower).*rand(7,60); 0.4*rand(3,60)-0.2; randi(4,1,60); rand(1,60); ...
            0.75+0.25*rand(1,60); 0.02*rand(7,60)-0.01];
        out.obs = obs.'; out.stages = {};
        learning = jsondecode(fileread(fullfile(target,"learning.json")));
        runs = learning.runs; if isstruct(runs), runs = num2cell(runs); end
        for k = 1:numel(runs)
            a = agents([agents.name]==string(runs{k}.controller));
            s = load(stageFile(output,a,runs{k}.step),"policy"); control = frozenController(s.policy,cfg);
            act = zeros(7,60); for j = 1:60, act(:,j) = control(obs(:,j),[]); end
            out.stages{k} = struct("controller",a.name,"step",runs{k}.step,"action",act.');
        end
        % Hand-placed points: short, long, a jump beyond practice, and an early policy.
        low = cfg.workspaceMin; high = cfg.workspaceMax;
        near = zeros(3,12); at = [0.42;0;0.42];
        for k = 1:12
            step = randn(3,1); at = min(max(at+0.09*step/norm(step),low+0.03),high-0.05); near(:,k) = at;
        end
        sets = {near(:,1),near(:,1:3),near(:,1:5),near,[0.64 0.31 0.64 0.31;0.29 -0.29 -0.29 0.29;0.16 0.59 0.59 0.16]};
        plan = [repmat({"SAC",280097},5,1) num2cell((1:5).');repmat({"TD3",300000},5,1) num2cell((1:5).'); ...
            {"SAC",60000,3;"TD3",250313,3}];
        out.play = cell(1,height(plan));
        for k = 1:height(plan)
            a = agents([agents.name]==plan{k,1});
            s = load(stageFile(output,a,plan{k,2}),"policy");
            r = appPlayground(frozenController(s.policy,cfg),sets{plan{k,3}},cfg);
            out.play{k} = struct("controller",a.name,"step",plan{k,2},"points",sets{plan{k,3}}.',"reached",r.reached, ...
                "reason",r.reason,"steps",r.steps,"xyz",r.position.');
            fprintf("%s %d, %d points: %d reached, %s, %d steps\n",a.name,plan{k,2},width(sets{plan{k,3}}),r.reached,r.reason,r.steps)
        end
        target = fullfile(root,"showcase","tests");
        write("matlab-app-checks.json",out)
end

    function write(name,data)
        if ~isfolder(target), mkdir(target), end
        file = fopen(fullfile(target,name),"w","n","UTF-8");
        closing = onCleanup(@()fclose(file));
        fwrite(file,jsonencode(data),"char");
        fprintf("Wrote %s\n",name)
    end
end

function run = compactRun(t,controller,route)
% One saved run. Joints in 1e-5 rad and positions in 1e-5 m, stored as integers to keep the page small.
run = struct("controller",controller,"route",route, ...
    "q",reshape(round(1e5*t{:,compose("Q%d",1:7)}).',1,[]), ...
    "xyz",reshape(round(1e5*t{:,["X","Y","Z"]}).',1,[]), ...
    "active",t.ActiveWaypoint.',"dwell",t.Dwell.',"done",t.Completed.',"errorMm",round(1e4*t.ErrorM.')/10);
end

function run = stepValues(t,controller,route)
% The values the compact run leaves out: reward in 1e-4, joint moves in 1e-6 rad.
% The request is stored only where it differs from the applied move.
moves = t{:,compose("Increment%d",1:7)}; asked = t{:,compose("Requested%d",1:7)};
run = struct("controller",controller,"route",route,"reward",round(1e4*t.Reward.'), ...
    "moves",reshape(round(1e6*moves).',1,[]),"asked",[]);
if any(abs(asked-moves)>1e-12,"all"), run.asked = reshape(round(1e6*asked).',1,[]); end
end

function file = stageFile(output,agent,step)
file = fullfile(output,agent.run,"policies",compose("policy-%06d.mat",step));
assert(isfile(file),"Missing saved policy %s",file)
end

function text = pack(w)
% Network weights are single precision, so four bytes each lose nothing.
assert(isa(w,"single"),"Expected single-precision weights")
text = string(matlab.net.base64encode(typecast(reshape(w,1,[]),"uint8")));
end

function v = value(detail,id)
v = "";
if isfield(detail.config,id), v = detail.config.(id); end
end

function points = hull(body)
% The convex collision shape MATLAB itself checks, in the body frame.
points = zeros(0,3);
quiet = warning("off","MATLAB:structOnObject"); restore = onCleanup(@()warning(quiet));
if isprop(body,"Collisions") && isempty(body.Collisions), return; end
inner = struct(struct(body).BodyInternal);
shapes = struct(inner.CollisionsInternal).CollisionGeometries;
used = find(~cellfun(@isempty,shapes));
assert(isscalar(used),"Expected one collision shape on %s",body.Name)
shape = struct(shapes{used});
points = struct(shape.CollisionPrimitive).VisualMeshVertices;
points = [points ones(height(points),1)]*shape.LocalPose.';
points = points(:,1:3);
end

function actor = actorOf(policy)
quiet = warning("off","MATLAB:structOnObject"); restore = onCleanup(@()warning(quiet));
actor = struct(policy).Actor;
end
