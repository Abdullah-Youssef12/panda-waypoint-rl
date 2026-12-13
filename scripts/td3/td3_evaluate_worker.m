function evalDir = td3_evaluate_worker(source,folder,seed,count)
% String-only background entry point for td3_evaluate_launch; validation also runs in td3_evaluate.
evalDir = td3_evaluate(source,EvalFolder=folder,Seed=str2double(seed),Count=str2double(count));
end
