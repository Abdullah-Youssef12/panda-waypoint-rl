W = "D:/University/Selected Topics in Robotics and AI MCT464/Reinforcement Learning Project/panda-waypoint-rl";
cd(W); startup
R = W+"/output/td3-dev-20261212-100303-651";
cfg = projectConfig; model = pandaModel(cfg);
names = [string(model.tree.BodyNames) "base"];
idx = readtable(R+"/traces/index.csv",TextType="string");
E = readtable(R+"/episodes.csv",TextType="string");
fprintf("== episodes.csv: %d episodes, last GlobalStep %d\n",height(E),E.GlobalStep(end))
for s = 1:3
  e = E(E.Stage==s,:); if isempty(e), continue, end
  sc = e.Outcome=="self_collision";
  fprintf("stage %d: %d eps, self_coll %d, joint_limit %d, trunc %d, waypoints %d, eps with wp %d (of which self_coll %d)\n", ...
    s,height(e),sum(sc),sum(e.Outcome=="joint_limit"),sum(e.Truncated==1),sum(e.Waypoints),sum(e.Waypoints>0),sum(e.Waypoints>0 & sc))
  fprintf("   steps at self-coll: median %g, p10 %g, p90 %g, min %d, max %d; median MinErr %.4f FinalErr %.4f sat %.2f\n", ...
    median(e.Steps(sc)),prctile(e.Steps(sc),10),prctile(e.Steps(sc),90),min(e.Steps(sc)),max(e.Steps(sc)),median(e.MinErrorM),median(e.FinalErrorM(sc)),median(e.SaturationFraction))
  w = e(e.Waypoints>0,:);
  if ~isempty(w)
     fprintf("   waypoint eps: outcomes: "); disp(groupcounts(w.Outcome)'); disp(groupcounts(w,"Waypoints"))
     fprintf("   waypoint eps steps median %g\n",median(w.Steps))
  end
end
pairs = strings(0,1); rows = {};
for k = 1:height(idx)
  if idx.Outcome(k)~="self_collision", continue, end
  T = readtable(R+"/"+idx.File(k),TextType="string");
  last = T(end,:);
  qc = [last{1,"Candidate"+(1:7)}]'; qp = [last{1,"Q"+(1:7)}]';
  [hit,sep] = checkCollision(model.tree,[qc;model.gripper],Exhaustive="on",SkippedSelfCollisions=model.collisionSkips);
  [i,j] = find(triu(isnan(sep),1));
  p = strjoin(sort(names(i)+"/"+names(j)),"; ");
  % margin before the step
  [~,sp] = checkCollision(model.tree,[qp;model.gripper],Exhaustive="on",SkippedSelfCollisions=model.collisionSkips);
  pm = min(sp(sub2ind(size(sp),i,j)));
  req = [last{1,"Requested"+(1:7)}]; n = height(T); a = max(1,n-19);
  inc = T{a:n,"Increment"+(1:7)}; sat = mean(abs(inc)>=0.0099,1);
  net = sum(inc,1);
  err = T.ErrorM(a:n); slope = (err(end)-err(1))/(n-a);
  wp = sum(T.WaypointEvent); 
  [~,mi] = min(T.ErrorM);
  rows(end+1,:) = {idx.Episode(k),idx.Stage(k),n,p,pm,hit,mat2str(round(req*1000)/1000),mat2str(round(sat,2)),mat2str(round(net,3)),err(1),err(end),slope,wp,T.ActiveWaypoint(end),mi,min(T.ErrorM),mat2str(round(qp',2))}; %#ok<SAGROW>
  pairs(end+1) = p; %#ok<SAGROW>
end
X = cell2table(rows,VariableNames=["Ep","Stage","Steps","Pairs","PrevMargin","Hit","LastReq","Sat20","Net20","Err20ago","ErrEnd","ErrSlope","WpEvents","ActiveWp","MinErrStep","MinErr","QPrev"]);
writetable(X,"C:/Users/ahmed medhat/AppData/Local/Temp/claude/s/808538791385/scratchpad/coll3.csv");
disp(groupcounts(X,"Pairs"))
fprintf("== per-joint saturation over last 20 steps (mean over %d eps):\n",height(X));
S20 = cell2mat(cellfun(@str2num,X.Sat20,UniformOutput=false)); disp(round(mean(S20,1),2))
N20 = cell2mat(cellfun(@str2num,X.Net20,UniformOutput=false)); fprintf("mean net move last 20 (rad):\n"); disp(round(mean(N20,1),3)); fprintf("frac positive:\n"); disp(round(mean(N20>0,1),2))
fprintf("Err 20 ago median %.4f, end median %.4f, slope<0 frac %.2f, mean slope %.2e m/step\n",median(X.Err20ago),median(X.ErrEnd),mean(X.ErrSlope<0),mean(X.ErrSlope))
fprintf("min-err step / steps: median %.2f; MinErr median %.4f; eps with wp events %d\n",median(X.MinErrStep./X.Steps),median(X.MinErr),sum(X.WpEvents>0))
QP = cell2mat(cellfun(@str2num,X.QPrev,UniformOutput=false)); fprintf("q at contact median / limits:\n"); disp(round([median(QP,1); model.lower'; model.upper'],2))
start = readtable(R+"/"+idx.File(1),TextType="string"); fprintf("q start ep20: "); disp(round(start{1,"Q"+(1:7)},2))
disp(X(:,["Ep","Stage","Steps","Pairs","WpEvents","ActiveWp","MinErr","ErrEnd","ErrSlope","LastReq"]))
