function checkEVBus
% Check route inputs, simulate two representative runs and validate the report.
root=fileparts(mfilename('fullpath'));
modelDir=fullfile(root,'Modeling');
previous=path;
restorePath=onCleanup(@()path(previous));
addpath(modelDir,fullfile(root,'Analysis'))
mdl='EV_Bus_2027';
file=fullfile(modelDir,[mdl '.slx']);
if bdIsLoaded(mdl)
    assert(strcmpi(get_param(mdl,'FileName'),file) && strcmp(get_param(mdl,'Dirty'),'off'), ...
        'Save any model edits and close other versions of EV_Bus_2027 before testing.')
else
    load_system(file)
    closeModel=onCleanup(@()close_system(mdl,0));
end
routes=dir(fullfile(modelDir,'Route','*.mat'));
assert(~isempty(routes),'No route files found.')
[names,~,~,units]=evBusSignals();
work=tempname;mkdir(work)
cache=Simulink.fileGenControl('getConfig');
restore=onCleanup(@()Simulink.fileGenControl('setConfig','config',cache));
Simulink.fileGenControl('set','CacheFolder',work,'createDir',true)
inputs={};
for mode=["time","distance"]
    for f=routes'
        p=evBusInit([],f.name,char(mode));
        assert(~p.ctrl.cpc.cruiseEnabled && ~any(p.bdry.env.cruise.flag))
        assert(p.ctrl.bms.BMS_EOL_LimCellCpAh==p.phys.eess.cell_capacity)
        if ~strcmp(f.name,'Munich_Ingolstadt.mat'),continue,end
        % Same duty in both modes. Include the disabled default and an active test.
        enabled=mode=="distance";
        if enabled,p=evBusInit([],f.name,char(mode),true);end
        in=Simulink.SimulationInput(mdl);
        in=in.setVariable('sMP',p);
        in=in.setModelParameter('InitFcn','','StopFcn','','ReturnWorkspaceOutputs','on');
        L=evBusLog(sim(in),p);
        assert(L.env_routeComplete(end) && any(L.sta_CCFlag)==enabled)
        assert(max(abs(diff(L.sec)-p.logDt))<1e-7)
        assert(isequal(L.HVB_AvgCellTemp,L.eess_average_Temperature,L.eess_T_CellAvg))
        for j=1:numel(names)
            [x,u]=evBusSignalValue(L,p,names(j));
            assert(u==units(j) && isequal(size(x),size(L.sec)) && all(isfinite(x)), ...
                'Invalid channel or unit for %s',names(j))
        end
        data=struct('logout',L,'sMP',p);
        inputs{end+1}=fullfile(work,char(mode+".mat")); %#ok<AGROW>
        save(inputs{end},'-struct','data','-v7.3')
    end
    fprintf('Initialized %d routes in %s mode.\n',numel(routes),mode)
end
assert(numel(inputs)==2,'The Munich_Ingolstadt.mat test route is missing.')
cleanup=onCleanup(@()delete(inputs{:}));
runAnalysisTests(inputs)
fprintf('Checked %d Excel expressions and units in both runs.\n',numel(names))
end
