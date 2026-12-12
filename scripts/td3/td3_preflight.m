function checks = td3_preflight(spec)
% Check that a TD3 run can start: software, paths, disk, seeds, budget, overrides and resume compatibility.
arguments
    spec (1,1) struct
end
rows = cell(0,3);
cfg = projectConfig;
root = fileparts(fileparts(fileparts(mfilename("fullpath"))));

%% Software
v = ver;
products = string({v.Name});
add("MATLAB",~isMATLABReleaseOlderThan("R2026a"),"Release "+string(version("-release")),false)
for p = ["Reinforcement Learning Toolbox","Deep Learning Toolbox","Robotics System Toolbox"]
    add(p,any(products==p),ternary(any(products==p),"installed","missing"),false)
end
lic = license("test","Reinforcement_Learn_Toolbox");
add("RL licence",lic,ternary(lic,"available","not available"),false)

%% Spec, seeds and overrides
if ~isfield(spec,"rewardOverrides"), spec.rewardOverrides = struct(); end
try
    spec = td3Revalidate(spec);   % every field, reward overrides included
    add("Spec",true,spec.mode+" "+spec.name+", "+spec.budget+" steps",false)
catch err
    add("Spec",false,err.message,false)
end
seeds = [cfg.trainSeeds cfg.agentSeed];
add("Seeds",~any(seeds==cfg.evaluationSeed) && cfg.evaluationSeed==301, ...
    "train "+join(string(cfg.trainSeeds),"/")+", agent "+cfg.agentSeed+"; 301 is not used",false)
n = numel(fieldnames(spec.overrides));
add("Overrides",true,ternary(n==0,"none: R2026a defaults",n+" TD3 option(s), note: "+spec.approvalNote),false)
rewardText = "shared cfg.reward";
for key = string(fieldnames(spec.rewardOverrides)).'
    rewardText = rewardText+", "+key+"="+spec.rewardOverrides.(key);
end
add("Reward",true,replace(rewardText,"shared cfg.reward, ","TD3-only variant: "),false)
try
    [~,variantText] = td3Variant(spec.variant);
    add("Variant",true,ternary(variantText=="off","off: R2026a TD3 as in runs 1-3","TD3-only: "+variantText),false)
catch err
    add("Variant",false,err.message,false)
end
if spec.resumeFrom==""
    add("Resume",true,"fresh run",false)
else
    % The trainer's own rule (td3Continuation): a reward change or an unusable checkpoint fails here.
    try
        runCfg = cfg;
        for key = string(fieldnames(spec.rewardOverrides)).'
            runCfg.reward.(key) = spec.rewardOverrides.(key);
        end
        [~,ck] = td3LoadCheckpoint(spec.resumeFrom);
        [kind,notes] = td3Continuation(ck,spec,runCfg,td3SourceSnapshot("").td3Digest);
        add("Resume",true,kind+" from "+ck.runId+"/"+ck.id+join([""; notes(:)],"; "),false)
    catch err
        add("Resume",false,err.message,false)
    end
end
add("Monitor",true,ternary(spec.monitor,"Training Monitor on","telemetry files only"),false)

%% Paths and disk
need = ["src/td3/td3RunSpec.m","scripts/td3/td3_train.m","src/agents/makeTD3.m","src/env/taskStep.m"];
missing = need(~arrayfun(@(f) isfile(fullfile(root,f)),need));
add("Files",isempty(missing),ternary(isempty(missing),"all present","missing "+join(missing,", ")),false)
out = fullfile(root,"output");
add("Output folder",isfolder(out),out,false)
freeGB = diskFreeGB(out);
add("Free disk",freeGB>=2,sprintf("%.1f GB free",freeGB),true)
checks = cell2table(rows,VariableNames=["Check","Status","Detail"]);
checks.Status = string(checks.Status);

    function add(name,ok,detail,warnOnly)
        rows(end+1,:) = {string(name),ternary(ok,"pass",ternary(warnOnly,"warn","fail")),string(detail)};
    end
end

function gb = diskFreeGB(folder)
gb = NaN;
try
    f = java.io.File(char(folder));
    gb = double(f.getUsableSpace())/2^30;
catch
end
end

function out = ternary(c,a,b)
if c, out = a; else, out = b; end
end
