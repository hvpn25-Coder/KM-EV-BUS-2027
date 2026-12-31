function [rows,series]=evSignalReview(L,modelDir,ix,P)
% Workbook expressions use the parameters saved with this run.
rows=cell(0,7);series=struct;
book=fullfile(modelDir,'EV_Bus_2027_Model_Info.xlsx');
if ~isfile(book),return,end
oldPath=path;restore=onCleanup(@()path(oldPath)); %#ok<NASGU>
addpath(modelDir)
[expressions,~,~,units,raw]=evBusSignals();
headers={'Time','ENVIRONMENT System','DRIVER System','Common Powertrain Controller System', ...
    'Electric Drive System','Pnuematic Brake System','Mechanical Dynamic System','Battery System', ...
    'Battery Management System','Auxilary System','Battery pack maps','BMS limits per pack','Brake Resistor'};
groups={'Time','Environment','Driver','CPC','Drive','Brakes','Mechanical','Battery','BMS','Auxiliary','Battery pack','BMS per pack','Brake resistor'};
group='';idx=0;
for j=1:size(raw,1)
    label=raw{j,1};entry=raw{j,2};
    if ~ischar(entry)
        if ischar(label)
            k=find(strcmpi(strtrim(label),headers),1);
            if isempty(k),group=strtrim(label);else,group=groups{k};end
        end
        continue
    end
    label=replace(label,{'Tranmission','Derised','Avaivable','Accelration','Auxilary'}, ...
        {'Transmission','Desired','Available','Acceleration','Auxiliary'});
    for m=1:numel(strsplit(entry,','))
        idx=idx+1;
        expr=char(expressions(idx));u=char(units(idx));
        fields=regexp(expr,'(?<=logout\.)\w+','match');
        if strcmp(expr,['logout.' fields{1}])
            append(fields{1},u,label)
            continue
        end
        state='Calculated';lo=NaN;hi=NaN;
        data=evDriverNames(L);
        for f=1:numel(fields)
            name=fields{f};
            if isfield(data,name),continue,end
            legacy=strrep(strrep(name,'pne_brk_','pne_brake_'),'Pdl_pos','pdl_pos');
            if isfield(L,legacy)
                data.(name)=L.(legacy);state='Legacy calculation';
            else
                state='Unavailable';
            end
        end
        if ~strcmp(state,'Unavailable')
            x=evBusSignalValue(data,P,expr);
            lo=min(x);hi=max(x);
            if ~isempty(ix),series.(['Excel_' fields{1}])=round(double(x(ix(:))),8);end
        end
        rows(end+1,:)={group,label,expr,u,lo,hi,state}; %#ok<AGROW>
        for f=1:numel(fields)
            name=fields{f};
            if any(strcmp(rows(:,3),['logout.' name])),continue,end
            if contains(name,'trqPotential')
                append(name,'Nm',sprintf('Motor %d %s',f,erase(label,'Electric Motor ')))
            elseif endsWith(name,'BrakingPower')
                append(name,'kW',sprintf('Axle %d brake power',f))
            elseif startsWith(name,'pne_brk_') || contains(name,'TiLossRollRes')
                append(name,'Nm','Wheel torque')
            elseif startsWith(name,'drv_') || strcmp(name,'BrkPdlPosn_Cval')
                append(name,'1',[label ' fraction'])
            elseif startsWith(name,'ENM_')
                append(name,'kW','Recuperation limit magnitude')
            end
        end
    end
end
assert(idx==numel(expressions),'Incomplete signal catalogue.')
if isfield(L,'sta_CCFlag')
    group='Driver';
    append('sta_CCFlag','1','Cruise control active')
    append('drv_CCSetSpeed_kmh','km/h','Cruise speed setting')
end
if isfield(L,'cpc_CCBrakeReq')
    group='CPC';
    append('cpc_CCTractionReq','1','Cruise traction request')
    append('cpc_CCBrakeReq','1','Cruise brake request')
end
if isfield(L,'m_Way')
    group='Environment';
    append('m_Way','m','Scheduled distance')
    append('mps_SpeedRq','m/s','Requested speed')
    append('s_StopTime','s','Scheduled dwell at active stop')
    append('altitude_abs_startPos_m','m','Starting altitude')
    append('pct_Slope','%','Scheduled road grade')
    if isfield(L,'env_distanceMode')
        append('env_distanceMode','1','Distance mode active')
        append('env_routeComplete','1','Route complete')
        if isfield(L,'env_stopRequest')
            append('env_stopRequest','1','Stop requested')
            if isfield(L,'env_stopIndex'),append('env_stopIndex','1','Next stop index'),end
        end
    end
end
group='Drive';
append('hvs_zfCetrax_gbxIn_torque','Nm','Gearbox input torque')
append('hvs_zfCetrax_gbxIn_rotSpeed','rad/s','Gearbox input speed')
append('hvs_zfCetrax_gbxIn_power_kW','kW','Gearbox input power')
append('hvs_zfCetrax_gbxOut_power_kW','kW','Gearbox output power')
for motor=1:2
    append(sprintf('hvs_EMD%d_InverterLoss_W',motor),'W',sprintf('Motor %d inverter loss',motor))
    append(sprintf('hvs_EMD%d_MotorLoss_W',motor),'W',sprintf('Motor %d loss',motor))
    append(sprintf('hvs_EMD%d_DC_kW',motor),'kW',sprintf('Motor %d DC power',motor))
end
    function append(key,unit,description)
        source=key;state='Recorded';
        if ~isfield(L,key)
            legacy=strrep(strrep(key,'pne_brk_','pne_brake_'),'FiGradeRes','FiGradesRes');
            if ismember(key,{'HVB_AvgCellTemp','eess_T_CellAvg','eess_average_Temperature'})
                known=intersect({'HVB_AvgCellTemp','eess_T_CellAvg','eess_average_Temperature'},fieldnames(L),'stable');
                if ~isempty(known),legacy=known{1};end
            elseif strcmp(key,'BrkPdlPosn_Cval')
                legacy='drv_BrkPdlPosn_Cval';
                if ~isfield(L,legacy),legacy='drv_BrkPdl_pos';end
            end
            old=fieldnames(L);
            match=find(strcmpi(old,legacy),1);
            if ~isempty(match),source=old{match};end
            state=['Legacy ' source];
        end
        if strcmp(key,'eess_BatHW_P_SysPwr') && evLegacyBatteryPower(L)
            unit='kW';state='Legacy kW';
        elseif strcmp(key,'eess_BatHW_P_SysLossPwr') && ~isfield(L,'hvs_EMD1_ACT_DcLinkPower')
            unit='kW';state='Legacy kW';
        end
        lo=NaN;hi=NaN;
        if isfield(L,source)
            x=L.(source);lo=min(x(:));hi=max(x(:));
            if ~isempty(ix),series.(key)=round(double(x(ix(:))),8);end
        else
            state='Unavailable';
        end
        rows(end+1,:)={group,description,['logout.' key],unit,lo,hi,state};
    end
end
