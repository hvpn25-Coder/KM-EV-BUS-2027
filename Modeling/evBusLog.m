function logout = evBusLog(output,P)
% Convert subsystem arrays to the Signals sheet names. Pedals are fractions.
fromSimulation = nargin>0;
a = channel('evEnvironment');
logout.sec = a(:,1);
logout.drv_v_des_kmh = a(:,2);
logout.env_road_slope_pct = a(:,3);
logout.env_Temperature = a(:,4);
logout.sta_CCFlag = a(:,5);
logout.drv_CCSetSpeed_kmh = a(:,6);
if nargin<2,P=evalin('base','sMP');end
road=P.bdry.env.road;
t=logout.sec;
logout.mps_SpeedRq=logout.drv_v_des_kmh/3.6;
logout.env_distanceMode=repmat(P.distanceMode,size(t));
if P.distanceMode
    status=channel('evRouteStatus');
    logout.s_StopTime=status(:,1);
    logout.env_stopIndex=status(:,2);
    logout.env_routeComplete=status(:,3);
    logout.env_stopRequest=status(:,4);
else
    % Integrate each linear segment of the original timed speed profile.
    segment=discretize(t, [P.route(1:end-1,1);inf]);
    station=P.bdry.env.stationIndex(segment);
    elapsed=t-P.route(segment,1);
    scheduled=interp1(P.route(:,1),P.route(:,2),t,'linear','extrap')/3.6;
    logout.m_Way=road.m_Way(station)+elapsed.*(road.mps_SpeedRq(station)+scheduled)/2;
    logout.s_StopTime=road.s_StopTime(station);
    logout.s_StopTime(P.bdry.env.stationIndex(segment+1)~=station | t>=P.route(end,1))=0;
    logout.env_routeComplete=double(t>=P.route(end,1)-1e-8);
end
logout.altitude_abs_startPos_m=repmat(road.altitude_abs_startPos_m,size(t));
logout.pct_Slope=logout.env_road_slope_pct;
a = channel('evDriver');
logout.drv_AccPdl_pos = a(:,1);
logout.BrkPdlPosn_Cval = a(:,2);
if ~P.distanceMode,logout.env_stopRequest=a(:,3);end
a = channel('evBMS');
logout.HVB_MaxChrgCurr = a(:,1);
logout.HVB_MaxDischrgCurr = a(:,2);
logout.HVB_PackMaxChrgCurr = a(:,3);
logout.HVB_PackMaxDischrgCurr = a(:,4);
a = channel('evAuxiliary');
logout.hvs_dcLink_aux_current = a(:,1);
a = channel('evBrakeResistor');
logout.hvs_BRC_ACT_PowerCh1_kW = a(:,1);
a = channel('evBattery');
logout.eess_PresBatCur = a(:,1);
logout.eess_PresBatVolt = a(:,2);
logout.HVB_SOC_Actl = a(:,3);
logout.HVB_AvgCellTemp = a(:,4);
logout.HVB_PackOCV_V = a(:,5);
logout.HVB_PackResistance_Ohm = a(:,6);
logout.HVB_PackCurrentPrev_A = a(:,7);
logout.HVB_PackLoss_W = a(:,8);
logout.HVB_Pwr_Cval = a(:,9); % Terminal kW, positive into the battery
logout.eess_wasteHeat_power = a(:,10); % Joule loss in kW across all packs
a = channel('evPowertrain');
% CPC torque channels are combined for both motors.
logout.CmdTrq_Req_PTIce1 = a(:,1);
logout.MaxAvlEmot1Trq_Cval = a(:,2);
logout.MinAvlEmot1Trq_Cval = a(:,3);
logout.ENM_TracPwrLim_Cval = a(:,4);
logout.ENM_RecupPwrLim_Cval = a(:,5); % Positive kW magnitude
logout.cpc_CCTractionReq = a(:,6); % Normalized request before torque limits
logout.cpc_CCBrakeReq = a(:,7); % Fraction of full brake force
% Verify the simulated commands before the configurator saves a run.
active=logout.sta_CCFlag==1;
assert(P.ctrl.cpc.cruiseEnabled || ~any(active),'Cruise active while disabled.')
assert(all(logout.drv_AccPdl_pos(active)==0 & logout.BrkPdlPosn_Cval(active)==0), ...
    'Driver pedals must be zero during CPC cruise control.')
assert(all(logout.cpc_CCTractionReq(~active)==0 & logout.cpc_CCBrakeReq(~active)==0), ...
    'CPC cruise requests must be zero under driver control.')
a = channel('evElectricDrive');
logout.hvs_EMD1_ACT_Torque_Nm = a(:,1);
logout.hvs_zfCetrax_em1_trqPotential_max = a(:,2);
logout.hvs_zfCetrax_em1_trqPotential_min = a(:,3);
logout.hvs_EMD1_ACT_Motorspeed = a(:,4); % RPM, shared by both motors
logout.hvs_zfCetrax_gbxOut_torque = a(:,5);
logout.hvs_zfCetrax_gbxOut_rotSpeed = a(:,6); % rad/s
logout.hvs_zfCetrax_gbx_gearAct = a(:,7);
logout.hvs_zfCetrax_gbx_gearRatio = a(:,8);
logout.hvs_EMD2_ACT_Torque_Nm = a(:,9);
logout.hvs_zfCetrax_em2_trqPotential_max = a(:,10);
logout.hvs_zfCetrax_em2_trqPotential_min = a(:,11);
% Identical motors operate at the same speed and split torque equally.
logout.hvs_EMD1_MotorLoss_W = a(:,12);
logout.hvs_EMD1_InverterLoss_W = a(:,14);
logout.hvs_EMD2_MotorLoss_W = a(:,12);
logout.hvs_EMD2_InverterLoss_W = a(:,14);
logout.hvs_EMD1_DC_kW = a(:,13);
logout.hvs_EMD2_DC_kW = a(:,13);
% The two installed motors share voltage, speed, torque and DC power equally.
logout.hvs_zfCetrax_drive_emot_voltage = a(:,17);
logout.hvs_zfCetrax_gbx_pwrLoss_info = a(:,18); % kW
logout.hvs_cables_WasteHeat_power = a(:,19); % kW across the combined DC drive cables
logout.hvs_zfCetrax_gbxIn_torque = a(:,1)+a(:,9); % Nm, both motors
logout.hvs_zfCetrax_gbxIn_rotSpeed = a(:,4)*pi/30; % rad/s
logout.hvs_zfCetrax_gbxIn_power_kW = logout.hvs_zfCetrax_gbxIn_torque.*logout.hvs_zfCetrax_gbxIn_rotSpeed/1000;
logout.hvs_zfCetrax_gbxOut_power_kW = a(:,5).*a(:,6)/1000;
logout.hvs_EMD2_ACT_Motorspeed = a(:,4);
for k = 1:2
    logout.(sprintf('hvs_EMD%d_ACT_DcLinkPower',k)) = a(:,15);
    logout.(sprintf('hvs_zfCetrax_pe%d_curDC',k)) = a(:,16);
    logout.(sprintf('hvs_zfCetrax_em%d_pwrLoss',k)) = a(:,12)/1000;
end
% Reserved channels for motors absent from this two-motor vehicle.
inactive = zeros(size(logout.sec));
for k = 3:4
    logout.(sprintf('hvs_EMD%d_ACT_DcLinkPower',k)) = inactive;
    logout.(sprintf('hvs_EMD%d_ACT_Torque_Nm',k)) = inactive;
    logout.(sprintf('hvs_EMD%d_ACT_Motorspeed',k)) = inactive;
end
a = channel('evPneumaticBrake');
% Signed wheel torques (Nm) and positive dissipation per axle (kW).
for k = 1:4
    logout.(sprintf('pne_brk_Axle%d_left_torque',k)) = a(:,k);
    logout.(sprintf('pne_brk_Axle%d_right_torque',k)) = a(:,k+4);
    logout.(sprintf('pne_brk_Axle%d_BrakingPower',k)) = a(:,k+8);
end
a = channel('evVehicleDynamics');
logout.mec_axle_TorqueIn_Nm = a(:,11);
logout.mec_axle_SpeedOut_RPM = a(:,12);
logout.mec_axle_TorqueLoss_Nm = a(:,13);
logout.mec_axle_TorqueOut_Nm = a(:,14);
logout.mec_axle_PowerLoss_kW = a(:,15);
logout.mec_veh_FWheelTraction_info = a(:,1);
logout.mec_veh_FiGradeRes_info = a(:,2);
logout.mec_veh_FiAirDrag_info = a(:,3);
logout.mec_veh_transAcc = a(:,4); % m/s^2
logout.mec_veh_transVel = a(:,5); % m/s
logout.mec_veh_transPos = a(:,6); % m
if P.distanceMode
    logout.m_Way=min(logout.mec_veh_transPos,road.m_Way(end));
end
for k = 1:4
    logout.(sprintf('mec_brk_Wheel%d_TiLossRollRes_info',k)) = a(:,6+k); % Nm
end

% Convert to each alias unit without changing the base signal.
[~,aliases,scales] = evBusSignals();
for j = 1:size(aliases,1)
    source = aliases{j,1};
    alias = aliases{j,2};
    assert(isfield(logout,source),'Missing signal logout.%s for alias %s.',source,alias)
    samples = logout.(source)*scales(j);
    assert(~isfield(logout,alias) || isequaln(samples,logout.(alias)), ...
        'Conflicting signal alias logout.%s.',alias)
    logout.(alias) = samples;
end

    function values = channel(name)
        if fromSimulation
            values = output.get(name);
        else
            values = evalin('base',name);
        end
    end
end
