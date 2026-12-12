W = "D:/University/Selected Topics in Robotics and AI MCT464/Reinforcement Learning Project/panda-waypoint-rl";
cd(W); startup
R = W+"/output/td3-dev-20261212-100303-651";
disp(td3_actor_probe(R,["ckpt-0060000" "ckpt-0150000" "ckpt-0160083"]))
cfg = projectConfig; model = pandaModel(cfg);
cases = sampleCases(model,cfg,cfg.tuningSeed,10,3);
O = zeros(20,10); for k=1:10, O(:,k) = taskReset(model,cases(k),cfg); end
actor = getActor(load(R+"/checkpoints/ckpt-0160083/agent.mat","agent").agent);
act = @(o) double(cell2mat(getAction(actor,{o})));
A = zeros(7,10); for k=1:10, A(:,k)=act(O(:,k)); end
fprintf("greedy actions on 10 seed-201 starts (rows joints):\n"); disp(round(A,4))
fprintf("sign pattern per case:\n"); disp(sign(A)')
groups = {1:7,8:10,11:13,14:20}; gn = ["q","targetErr","idx/dwell/time","prevInc"];
for g = 1:4
  D = zeros(7,90); n=0;
  for k=1:10, for m=1:10, if k==m, continue, end
     o = O(:,k); o(groups{g}) = O(groups{g},m); n=n+1; D(:,n) = act(o)-A(:,k); end, end
  fprintf("swap %-15s across cases: mean |da| %.2e rad\n",gn(g),mean(abs(D),"all"))
end
% flip the target error sign: a policy that reads the error should reverse its move
F = zeros(7,10); for k=1:10, o=O(:,k); o(8:10)=-o(8:10); F(:,k)=act(o); end
fprintf("negated target error: mean |da| %.2e, cos(a, a_neg) %.3f\n",mean(abs(F-A),"all"),mean(sum(A.*F)./vecnorm(A)./vecnorm(F)))
% obs scale over the 10 starts
fprintf("obs abs mean by group: q %.3f err %.3f idx/dwell/time %.3f prevInc %.3f\n",mean(abs(O(1:7,:)),"all"),mean(abs(O(8:10,:)),"all"),mean(abs(O(11:13,:)),"all"),mean(abs(O(14:20,:)),"all"))
