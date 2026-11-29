function folder = record_failure_demos(validationFolder,cfg)
% Add the two TA failure demos using saved cases, without rerunning validation.
% Writes CSV/MAT/JSON only in a separate run; the saved validation stays intact.
saved = load(fullfile(validationFolder,"scripted-cases.mat"),"original");
fixtures = load(fullfile(validationFolder,"safety-fixtures.mat"),"fixtures");
if nargin<2
    settings = load(fullfile(validationFolder,"cases.mat"),"cfg");
    cfg = settings.cfg;
end

%% 1. Reuse a matching demo run or record just these two short episodes
required = ["joint-limit.csv","self-collision.csv","failure-cases.mat", ...
    "failure-summary.csv","test_results.csv","metadata.json"];
inputs = fullfile(validationFolder,["scripted-cases.mat","safety-fixtures.mat","cases.mat"]);
folder = runEvidence("termination-demos",cfg,required,@produce,inputs);
disp(readtable(fullfile(folder,"failure-summary.csv")))

    function out = produce
        out = makeRunFolder("termination-demos");
        checks = failureEvidence(pandaModel(cfg),cfg,saved.original,fixtures.fixtures,out);
        writetable(checks,fullfile(out,"test_results.csv"))
        writeRunMetadata(out,struct("configuration",cfg,"scriptedTraces",2, ...
            "sourceValidation",string(validationFolder),"mediaExported",false));
    end
end
