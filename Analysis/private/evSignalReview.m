function [rows,series]=evSignalReview(L,modelDir,ix)
% Each workbook alias has its own native display unit. Keep the saved log intact.
rows=cell(0,7);series=struct;
book=fullfile(modelDir,'EV_Bus_2027_Model_Info.xlsx');
if ~isfile(book),return,end
raw=readcell(book,'Sheet','Signals','Range','B2:D200','UseExcel',false);
group='';
for j=1:size(raw,1)
    label=raw{j,1};entry=raw{j,2};
    if ~ischar(label),continue,end
    if ~ischar(entry)||~startsWith(strtrim(entry),'logout.')
        group='';
        if strcmpi(strtrim(label),'Electric Drive System'),group='Drive';end
        if strcmpi(strtrim(label),'Battery System'),group='Battery';end
        continue
    end
    if isempty(group),continue,end
    label=strrep(label,'Tranmission','Transmission');
    names=strtrim(split(string(entry),','));
    units="1";
    if ischar(raw{j,3}),units=strtrim(split(string(raw{j,3}),','));end
    if isscalar(units),units=repmat(units,numel(names),1);end
    assert(numel(units)==numel(names),'Check units in Signals!D%d.',j+1)
    for m=1:numel(names)
        key=char(extractAfter(names(m),'logout.'));
        u=char(units(m));
        if strcmp(u,'Degree Celcius'),u='°C';elseif strcmp(u,'rad per sec'),u='rad/s';end
        if contains(key,'+')
            terms=split(erase(key,'logout.'),'+');
            for p=1:numel(terms)
                append(terms{p},u,sprintf('Motor %d %s',p,erase(label,'Electric Motor ')))
            end
        else
            append(key,u,label)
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
end
group='Battery';
append('HVB_PackLoss_W','W','Joule loss per pack')
    function append(key,unit,description)
        source=key;state='Recorded';
        if ~isfield(L,key)
            switch key
                case 'hvs_zfCetrax_gbxOut_rotSpeed',source='hvs_zfCetrax_gbxOut_rotspeed';
                case 'hvs_zfCetrax_gbx_pwrLoss_info',source='hvs_zfCetrax_gbx_PwrLoss_info';
            end
            state=['Legacy ' source];
        end
        if strcmp(key,'eess_BatHW_P_SysLossPwr') && ~isfield(L,'hvs_EMD1_ACT_DcLinkPower')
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
