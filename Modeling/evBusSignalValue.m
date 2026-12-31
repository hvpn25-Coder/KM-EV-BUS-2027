function [signal,unit] = evBusSignalValue(L,P,expression)
% Interpret only the operations used by the Signals sheet.
expr = regexprep(char(expression),'\s','');
suffix = ')/(sMP.global.mec_rWheelDriven*0.001)';
isBrakeForce = startsWith(expr,'(') && endsWith(expr,[suffix '*(-1)']);
isRollingForce = startsWith(expr,'(') && endsWith(expr,suffix);
if isBrakeForce || isRollingForce
    if isBrakeForce
        suffix = [suffix '*(-1)'];
    end
    expr = expr(2:end-numel(suffix));
end
terms = strsplit(expr,'+');
signal = 0;
for k = 1:numel(terms)
    token = regexp(terms{k},'^logout\.([A-Za-z]\w*)(.*)$','tokens','once');
    assert(~isempty(token) && isfield(L,token{1}),'Unknown signal in %s',expression)
    value = L.(token{1});
    if nargout>1,termUnit=loggedUnit(token{1});end
    switch token{2}
        case ''
            % The raw signal already uses the requested units.
        case '*100'
            value = value*100;
            termUnit="%";
        case '*(-1)'
            value = -value;
        case '*30/pi'
            value = value*30/pi;
            termUnit="RPM";
        case '*sMP.global.mec_massVehicle_kg'
            value = value*P.global.mec_massVehicle_kg;
            termUnit="N";
        case '*3.6'
            value = value*3.6;
            termUnit="km/h";
        case '/1000'
            value = value/1000;
            termUnit="km";
        otherwise
            error('Unsupported signal expression %s',expression)
    end
    if nargout>1
        if k==1,unit=termUnit;end
        assert(unit==termUnit,'Incompatible units in %s',expression)
    end
    signal = signal + value;
end
if isBrakeForce
    unit="N";
    signal = -signal/(P.global.mec_rWheelDriven*0.001);
elseif isRollingForce
    unit="N";
    signal = signal/(P.global.mec_rWheelDriven*0.001);
end
end

function u=loggedUnit(key)
% Native model units, independent of the workbook's requested display units.
switch key
    case 'sec',u="s";
    case 'drv_v_des_kmh',u="km/h";
    case {'env_road_slope_pct','HVB_SOC_Actl'},u="%";
    case {'env_Temperature','HVB_AvgCellTemp','eess_average_Temperature','eess_T_CellAvg'},u="°C";
    case {'drv_AccPdl_pos','BrkPdlPosn_Cval','hvs_zfCetrax_gbx_gearAct','hvs_zfCetrax_gbx_gearRatio'},u="1";
    case {'mec_veh_FWheelTraction_info','mec_veh_FiGradeRes_info','mec_veh_FiAirDrag_info'},u="N";
    case 'mec_veh_transAcc',u="m/s²";
    case 'mec_veh_transVel',u="m/s";
    case 'mec_veh_transPos',u="m";
    case {'HVB_PackOCV_V','eess_PresBatVolt','hvs_zfCetrax_drive_emot_voltage'},u="V";
    case 'HVB_PackResistance_Ohm',u="Ω";
    case {'HVB_MaxChrgCurr','HVB_MaxDischrgCurr','HVB_PackMaxChrgCurr','HVB_PackMaxDischrgCurr', ...
          'HVB_PackCurrentPrev_A','HVB_Curr_Cval','eess_PresBatCur','hvs_dcLink_aux_current', ...
          'hvs_zfCetrax_pe1_curDC','hvs_zfCetrax_pe2_curDC'},u="A";
    case {'HVB_PackLoss_W','eess_BatHW_P_SysPwr','eess_BatHW_P_SysLossPwr'},u="W";
    case {'HVB_Pwr_Cval','hvs_cables_WasteHeat_power','eess_wasteHeat_power','ENM_TracPwrLim_Cval','ENM_RecupPwrLim_Cval'},u="kW";
    case {'CmdTrq_Req_PTIce1','MaxAvlEmot1Trq_Cval','MinAvlEmot1Trq_Cval'},u="Nm";
    otherwise
        if endsWith(key,'_ACT_DcLinkPower'),u="W";
        elseif endsWith(key,{'_kW','_BrakingPower','_pwrLoss','_pwrLoss_info'}),u="kW";
        elseif endsWith(key,{'_Motorspeed','_RPM'}),u="RPM";
        elseif endsWith(key,'_rotSpeed'),u="rad/s";
        elseif endsWith(key,{'_Nm','_torque','_trq','_trqPotential_max','_trqPotential_min','_TiLossRollRes_info'}),u="Nm";
        else,error('No model unit defined for logout.%s.',key)
        end
end
end
