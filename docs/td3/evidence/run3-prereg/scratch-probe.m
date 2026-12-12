W = "D:/University/Selected Topics in Robotics and AI MCT464/Reinforcement Learning Project/panda-waypoint-rl";
cd(W); startup
cfg = projectConfig; model = pandaModel(cfg);
cases = sampleCases(model,cfg,cfg.tuningSeed,10,3);
c1 = jsondecode(fileread(fullfile(W,"output/td3-dev-20261212-043248-131/cases.json"))).stage1;
c1.targets = c1.targets.'; if size(c1.targets,1)~=3, c1.targets = c1.targets.'; end
obs = {}; dirs = {};
for k = 1:numel(cases)
    [o,s] = taskReset(model,cases(k),cfg); obs{end+1} = o; dirs{end+1} = descent(model,s.q,o(8:10)); %#ok<SAGROW>
end
runs = ["td3-dev-20261212-014624-317","td3-dev-20261212-043248-131"];
fprintf("run ckpt | mean|a| actor | cos(a,downhill) | actor weight norm | critic slope |dQ/da|*0.01 | cos(dQ/da,downhill) | Q(s,0)\n")
for r = runs
    for id = ["ckpt-0010055","ckpt-0010036","ckpt-0060000","ckpt-0150000","ckpt-0300000"]
        f = fullfile(W,"output",r,"checkpoints",id,"agent.mat");
        if ~isfile(f), continue, end
        agent = load(f,"agent").agent; actor = getActor(agent); critics = getCritic(agent); critic = critics(1);
        p = getLearnableParameters(actor); wn = sqrt(sum(cellfun(@(x) sum(extractdata(dlarray(x)).^2,"all"),p)));
        A = []; ca = []; G = []; cg = []; Q0 = [];
        for k = 1:numel(obs)
            a = getAction(actor,{obs{k}}); a = double(a{1});
            A(end+1) = mean(abs(a)); ca(end+1) = cosd2(a,dirs{k}); %#ok<SAGROW>
            g = zeros(7,1); h = 0.005;
            for j = 1:7
                e = zeros(7,1); e(j) = h;
                g(j) = (double(getValue(critic,{obs{k}},{e})) - double(getValue(critic,{obs{k}},{-e})))/(2*h);
            end
            G(end+1) = norm(g)*0.01; cg(end+1) = cosd2(g,dirs{k}); Q0(end+1) = double(getValue(critic,{obs{k}},{zeros(7,1)})); %#ok<SAGROW>
        end
        fprintf("%s %s | %.5f | %+.2f | %.2f | %.4f | %+.2f | %.2f\n",extractAfter(r,17),id,mean(A),mean(ca),wn,mean(G),mean(cg),mean(Q0))
    end
end
function d = descent(model,q,err)
% Joint direction that moves the tool towards the target: J' * err.
J = zeros(3,7); p0 = pandaPose(model,q);
for j = 1:7, dq = zeros(7,1); dq(j) = 1e-5; J(:,j) = (pandaPose(model,q+dq)-p0)/1e-5; end
d = J.'*err;
end
function c = cosd2(a,b)
c = dot(a(:),b(:))/(norm(a)*norm(b)+eps);
end
