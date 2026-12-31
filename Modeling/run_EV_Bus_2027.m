% Save vehicle edits in Excel and drive-cycle edits in Route/Stuttgart_Hamburg.mat.
open_system('EV_Bus_2027');
sim('EV_Bus_2027');
reviewBusRun(logout,sMP);

function reviewBusRun(L,P)
[names,aliases,scales,units] = evBusSignals();
for j = 1:size(aliases,1)
    assert(isequal(L.(aliases{j,1})*scales(j),L.(aliases{j,2})),'Signal aliases differ for %s.',aliases{j,1})
end
t = L.sec;
expected = floor(P.route(end,1)/P.logDt + 1e-8) + 1;
assert(numel(t)==expected && t(1)==0 && all(abs(diff(t)-P.logDt)<1e-8),'Incomplete time log.')
road=P.bdry.env.road;
expectedCC=P.ctrl.cpc.cruiseEnabled.*interp1(road.m_Way,road.sta_CCFlag,min(L.m_Way,road.m_Way(end)),'previous');
assert(isequal(L.sta_CCFlag,expectedCC) && all(L.sta_CCFlag(L.s_StopTime>0)==0),'Cruise flag mismatch.')
active=L.sta_CCFlag==1;
assert(all(L.drv_AccPdl_pos(active)==0 & L.BrkPdlPosn_Cval(active)==0),'Pedal input during cruise.')
assert(all(L.cpc_CCTractionReq(~active)==0 & L.cpc_CCBrakeReq(~active)==0),'Inactive cruise request.')
assert(all(L.drv_v_des_kmh(active)==L.drv_CCSetSpeed_kmh(active)),'Cruise speed mismatch.')
fprintf('Cruise active for %.2f km in %d sections.\n',P.ctrl.cpc.cruiseEnabled*sum(diff(road.m_Way).*road.sta_CCFlag(1:end-1))/1000,P.ctrl.cpc.cruiseEnabled*nnz(diff([0;road.sta_CCFlag])==1))
assert(all(abs(L.mps_SpeedRq*3.6-L.drv_v_des_kmh)<1e-8) && isequal(L.pct_Slope,L.env_road_slope_pct))
assert(all(diff(L.m_Way)>=-1e-6) && abs(L.m_Way(end)-road.m_Way(end))<1e-5,'Scheduled distance mismatch.')
assert(all(L.altitude_abs_startPos_m==road.altitude_abs_startPos_m) && all(L.mps_SpeedRq(L.s_StopTime>0)==0))
for i = 1:numel(names)
    [signal,unit] = evBusSignalValue(L,P,names(i));
    assert(unit==units(i),'Unit mismatch for %s. Model %s, Excel %s.',names(i),unit,units(i))
    assert(isequal(size(signal),size(t)) && all(isfinite(signal)),'Invalid data for %s',names(i))
    if contains(names(i),'pne_brk_Axle1_left_torque')
        friction = signal;
    elseif contains(names(i),'pne_brk_Axle1_BrakingPower')
        brakeKW = signal;
    elseif contains(names(i),'mec_massVehicle_kg')
        accelerationForce = signal;
    elseif contains(names(i),'Wheel1_TiLossRollRes_info')
        rollingForce = signal;
    elseif contains(names(i),'mec_veh_transVel')
        v = signal*3.6; % Convert logged m/s for speed tracking and plots only.
    elseif contains(names(i),'mec_veh_transPos')
        distanceKm = signal/1000; % The workbook logs metres.
    elseif contains(names(i),'gbxOut_rotSpeed')
        assert(all(abs(signal-L.hvs_zfCetrax_gbxOut_rotSpeed)<1e-8),'Gearbox speed must be rad/s.')
    end
end
I = L.eess_PresBatCur;
battery = P.phys.eess;
assert(all(abs(L.eess_BatHW_P_SysLossPwr-battery.HVBA_n*L.HVB_PackLoss_W)<1e-6),'Battery heat must be watts.')
assert(all(abs(L.hvs_zfCetrax_drive_emot_voltage-L.eess_PresBatVolt)<1e-6),'Drive voltage mismatch.')
for k=3:4
    for channel={'DcLinkPower','Torque_Nm','Motorspeed'}
        assert(all(L.(sprintf('hvs_EMD%d_ACT_%s',k,channel{1}))==0),'Inactive motor channel is nonzero.')
    end
end
assert(all(abs(L.HVB_Pwr_Cval-I.*L.eess_PresBatVolt/1000)<1e-8),'Terminal power mismatch.')
assert(all(abs(L.eess_BatHW_P_SysPwr-I.*L.eess_PresBatVolt)<1e-6),'Battery system power must be in watts.')
assert(all(L.eess_wasteHeat_power>=0 & abs(L.eess_wasteHeat_power- ...
    battery.HVBA_n*L.HVB_PackLoss_W/1000)<1e-8),'Total battery heat mismatch.')
assert(battery.cell_capacity==P.ctrl.bms.BMS_EOL_LimCellCpAh,'Pack capacity aliases disagree.')
usableAh = battery.cell_capacity*battery.HVBA_n*(battery.bat_soh/100);
fprintf('Battery health %.2f%%. Usable capacity %.2f Ah across %d packs.\n',battery.bat_soh,usableAh,battery.HVBA_n)
assert(all(L.HVB_SOC_Actl>=0 & L.HVB_SOC_Actl<=100) && abs(L.HVB_SOC_Actl(1)-battery.SOC_init)<1e-8,'Battery SOC mismatch.')
assert(abs(L.HVB_AvgCellTemp(1)-battery.Temp_init)<1e-8,'Initial battery temperature mismatch.')
packCharge = lookupLimit(P.ctrl.bms,'ChargeLimit',L);
packDischarge = lookupLimit(P.ctrl.bms,'DischargeLimit',L);
assert(all(abs(L.HVB_PackMaxChrgCurr-packCharge)<1e-6 & abs(L.HVB_PackMaxDischrgCurr-packDischarge)<1e-6),'BMS pack lookup mismatch.')
chargeLimit = battery.HVBA_n*packCharge;
dischargeLimit = battery.HVBA_n*packDischarge;
assert(all(abs(L.HVB_MaxChrgCurr-chargeLimit)<1e-6 & abs(L.HVB_MaxDischrgCurr-dischargeLimit)<1e-6),'Pack current limits mismatch.')
% One delayed current sample breaks the terminal voltage/current loop.
previous = L.HVB_PackCurrentPrev_A;
chargeOCV = struct('values',battery.ocvCharge,'tempC',battery.tempOcvChaTab,'socPct',battery.socOcvChaTab);
dischargeOCV = struct('values',battery.ocvDischarge,'tempC',battery.tempOcvDchTab,'socPct',battery.socOcvDchTab);
ocv = packValue(chargeOCV,dischargeOCV,L,previous);
chargeR = struct('values',battery.resChaTab,'tempC',battery.tempReChaTab,'socPct',battery.socReChaTab);
dischargeR = struct('values',battery.resDchTab,'tempC',battery.tempReDchTab,'socPct',battery.socReDchTab);
resistance = packValue(chargeR,dischargeR,L,previous);
heatR = packValue(chargeR,dischargeR,L,I);
assert(all(abs(ocv-L.HVB_PackOCV_V)<1e-6),'OCV lookup mismatch.')
assert(all(abs(resistance-L.HVB_PackResistance_Ohm)<1e-9),'Resistance lookup mismatch.')
assert(all(abs(ocv+previous.*resistance-L.eess_PresBatVolt)<1e-6 & L.eess_PresBatVolt>0),'Terminal voltage mismatch.')
assert(all(abs((I/battery.HVBA_n).^2.*heatR-L.HVB_PackLoss_W)<1e-6),'Pack heating mismatch.')
assert(all(I<=L.HVB_MaxChrgCurr+1e-6 & I>=L.HVB_MaxDischrgCurr-1e-6),'Battery current exceeds limit.')
T = L.hvs_EMD1_ACT_Torque_Nm + L.hvs_EMD2_ACT_Torque_Nm;
command = max(L.MinAvlEmot1Trq_Cval,min(L.CmdTrq_Req_PTIce1,L.MaxAvlEmot1Trq_Cval));
assert(all(abs(T-command)<1e-6),'Motor torque differs from limited CPC request.')
d = P.phys.hvs.drvEmot;
rpm = L.hvs_EMD1_ACT_Motorspeed;
omega = rpm*pi/30;
speed = min(rpm,d.emot_nTab_1stD(end));
maxNm = min(interp1(d.emot_nTab_1stD,d.emot_trqMaxRow,speed),P.driveKW*1000./max(omega,1e-6));
minNm = max(interp1(d.emot_nTab_1stD,d.emot_trqMinRow,speed),-P.regenKW*1000./max(omega,1e-6));
dc = zeros(size(t));
for k = 1:2
    torque = L.(sprintf('hvs_EMD%d_ACT_Torque_Nm',k));
    assert(isequal(torque,L.(sprintf('hvs_zfCetrax_em%d_trq',k))),'Motor %d torque alias mismatch.',k)
    upper = L.(sprintf('hvs_zfCetrax_em%d_trqPotential_max',k));
    lowerNm = L.(sprintf('hvs_zfCetrax_em%d_trqPotential_min',k));
    assert(all(torque>=lowerNm-1e-6 & torque<=upper+1e-6),'Motor %d exceeds torque limits.',k)
    assert(all(abs(upper-maxNm)<1e-6 & abs(lowerNm-minNm)<1e-6),'Motor %d limit curve mismatch.',k)
    power = L.(sprintf('hvs_EMD%d_DC_kW',k));
    watts = L.(sprintf('hvs_EMD%d_ACT_DcLinkPower',k));
    amps = L.(sprintf('hvs_zfCetrax_pe%d_curDC',k));
    radSec = L.(sprintf('hvs_zfCetrax_em%d_rotSpeed',k));
    assert(all(abs(watts-power*1000)<1e-6 & abs(watts-amps.*L.eess_PresBatVolt)<1e-6),'Drive DC power mismatch.')
    assert(all(abs(radSec-omega)<1e-8),'Drive angular speed mismatch.')
    assert(all(abs(L.(sprintf('hvs_zfCetrax_em%d_pwrLoss',k))*1000-L.(sprintf('hvs_EMD%d_MotorLoss_W',k)))<1e-6),'Motor loss units mismatch.')
    volts = min(max(L.eess_PresBatVolt,d.emot_vltTab_3rdD(1)),d.emot_vltTab_3rdD(end));
    expected = torque.*omega;
    for unit = {'Motor','Inverter'}
        name = unit{1};
        if strcmp(name,'Motor')
            table = d.emot_mot_pwrLoss;
        else
            table = d.emot_inv_pwrLoss;
        end
        loss = L.(sprintf('hvs_EMD%d_%sLoss_W',k,name));
        ref = interpn(d.emot_nTab_1stD,d.emot_trqTab_2nd,d.emot_vltTab_3rdD,table,speed,torque,volts,'linear');
        assert(all(loss>=0 & abs(loss-ref)<1e-6),'%s %d loss mismatch.',name,k)
        expected = expected + loss;
    end
    expected = expected/1000;
    assert(all(abs(expected-power)<1e-6),'Motor DC power mismatch.')
    dc = dc+power;
end
cableA=L.hvs_zfCetrax_pe1_curDC+L.hvs_zfCetrax_pe2_curDC;
cableKW=L.hvs_cables_WasteHeat_power;
assert(all(cableKW>=0 & abs(cableKW-cableA.^2*P.phys.hvs.cableResistance_Ohm/1000)<1e-8),'Cable heat mismatch.')
dc=dc+cableKW;
dumpKW=L.hvs_BRC_ACT_PowerCh1_kW;
acceptedKW=(L.HVB_MaxChrgCurr+L.hvs_dcLink_aux_current).*L.eess_PresBatVolt/1000;
assert(all(abs(L.ENM_RecupPwrLim_Cval-acceptedKW-P.brcPwrLim)<1e-6),'CPC recuperation ceiling mismatch.')
assert(all(abs(dumpKW-min(P.brcPwrLim,max(0,-dc-acceptedKW)))<1e-6),'Brake resistor allocation mismatch.')
assert(all(abs(dc+dumpKW+(I+L.hvs_dcLink_aux_current).*L.eess_PresBatVolt/1000)<1e-6),'DC link power imbalance.')
fprintf('Brake resistor %.4f kWh. Peak %.3f kW.\n',trapz(t,dumpKW)/3600,max(dumpKW))
assert(all(L.ENM_RecupPwrLim_Cval>=0 & L.ENM_TracPwrLim_Cval>=0),'Invalid power magnitude.')
gearRPM = L.hvs_zfCetrax_gbxOut_rotSpeed*30/pi;
gear = L.hvs_zfCetrax_gbx_gearAct;
ratios = P.ctrl.cpc.dep.iT(:);
assert(all(ismember(gear,1:3)) && all(ratios(gear)==L.hvs_zfCetrax_gbx_gearRatio),'Gear selection mismatch.')
assert(all(L.hvs_EMD1_ACT_Motorspeed(gear<3)<=P.shiftRPM+1e-6),'Lower gear exceeds RPM guard.')
assert(all(abs(gearRPM.*L.hvs_zfCetrax_gbx_gearRatio-L.hvs_EMD1_ACT_Motorspeed)<1e-6),'Gear speed mismatch.')
gb=P.phys.hvs.gbx;
mapKW=interpn(d.emot_nTab_1stD,gb.inputTorque_Nm,gb.gearNumber,gb.powerLoss_kW,speed,T,gear,'linear');
gbKW=L.hvs_zfCetrax_gbx_pwrLoss_info;
assert(all(abs(mapKW-gbKW)<1e-7 & gbKW>=-1e-10),'Gearbox loss lookup mismatch.')
assert(all(abs(L.hvs_zfCetrax_gbxIn_power_kW-L.hvs_zfCetrax_gbxOut_power_kW-gbKW)<1e-7),'Gearbox power balance mismatch.')
netTorque=T-gbKW*1000./max(omega,1e-6);
assert(all(abs(netTorque.*L.hvs_zfCetrax_gbx_gearRatio-L.hvs_zfCetrax_gbxOut_torque)<1e-6),'Gear torque mismatch.')
fprintf('Gearbox loss %.4f kWh. Peak %.3f kW.\n',trapz(t,gbKW)/3600,max(gbKW))
regen = max(0,-L.mec_veh_FWheelTraction_info);
assert(all(abs(regen+friction-P.brake*(L.BrkPdlPosn_Cval+L.cpc_CCBrakeReq))<1e-5),'Brake blending mismatch.')
% Match the forward-only velocity clamp used in the dynamics subsystem.
net = L.mec_veh_FWheelTraction_info-L.mec_veh_FiGradeRes_info-rollingForce-L.mec_veh_FiAirDrag_info-friction;
expectedForce = max(net,-P.global.mec_massVehicle_kg/P.dt*L.mec_veh_transVel);
assert(all(abs(expectedForce-accelerationForce)<1e-5),'Longitudinal force balance mismatch.')
assert(all(diff(distanceKm)>=0) && all(abs(distanceKm*1000-L.mec_veh_transPos)<1e-6),'Distance conversion mismatch.')
radiusM = P.global.mec_rWheelDriven*0.001;
dragN = 0.5*P.rho*P.phys.mec.aero.aeroCdA_m2.*L.mec_veh_transVel.^2;
normalN = P.global.mec_massVehicle_kg*P.g./hypot(1,L.env_road_slope_pct/100);
rollN = normalN.*P.phys.mec.mec_fRollCoeffOverall.*min(1,L.mec_veh_transVel/P.rollV);
assert(all(abs(dragN-L.mec_veh_FiAirDrag_info)<1e-6),'Aerodynamic drag mismatch.')
assert(all(abs(rollN-rollingForce)<1e-6),'Rolling resistance mismatch.')
rollingKWh=trapz(t,rollingForce.*L.mec_veh_transVel)/3.6e6;
rollingWork=trapz(L.mec_veh_transPos,rollN)/3.6e6;
fprintf('Rolling resistance %.5f kWh from power, %.5f kWh from distance. Peak force %.3f N.\n', ...
    rollingKWh,rollingWork,max(rollingForce))
ratio = P.global.mec_iDiffAxle;
ax = P.phys.mec.axle2;
tin = L.hvs_zfCetrax_gbxOut_torque;
outRPM = L.mec_veh_transVel*30/(pi*radiusM);
assert(all(abs(tin-L.mec_axle_TorqueIn_Nm)<1e-6 & abs(outRPM-L.mec_axle_SpeedOut_RPM)<1e-6),'Axle inputs mismatch.')
rpmAxis = ax.axleLoss_x_speedAxleOut_rpm;
torqueAxis = ax.axleLoss_y_torqueAxleIn_Nm;
lossNm = interp2(rpmAxis,torqueAxis,ax.axleLoss_map_torqueAxleIn_Nm, ...
    min(outRPM,rpmAxis(end)),min(max(tin,torqueAxis(1)),torqueAxis(end)));
tout = tin*ratio-lossNm;
assert(all(abs(lossNm-L.mec_axle_TorqueLoss_Nm)<1e-6 & abs(tout-L.mec_axle_TorqueOut_Nm)<1e-6),'Axle map mismatch.')
assert(all(abs(tout/radiusM-L.mec_veh_FWheelTraction_info)<1e-6),'Final drive force mismatch.')
lossKW = L.mec_axle_PowerLoss_kW;
assert(all(lossKW>=0 & abs(lossKW-(tin.*L.hvs_zfCetrax_gbxOut_rotSpeed-tout.*outRPM*pi/30)/1000)<1e-6),'Axle power imbalance.')
fprintf('Final drive losses %.3f kWh. Peak %.3f kW. Axle input %.1f to %.1f Nm. Peak %.1f rpm.\n',trapz(t,lossKW)/3600,max(lossKW),min(tin),max(tin),max(outRPM))
assert(all(abs(v/3.6*ratio/radiusM-L.hvs_zfCetrax_gbxOut_rotSpeed)<1e-6),'Final drive speed mismatch.')
assert(all(friction>=0 & brakeKW>=0 & abs(brakeKW-friction.*v/3600)<1e-6),'Service brake power mismatch.')
for k=1:4
    torque=L.(sprintf('pne_brk_Axle%d_left_torque',k))+L.(sprintf('pne_brk_Axle%d_right_torque',k));
    power=L.(sprintf('pne_brk_Axle%d_BrakingPower',k));
    assert(all(power>=0 & abs(power+torque.*L.mec_veh_transVel/(1000*radiusM))<1e-6), ...
        'Axle %d brake power must be positive dissipation in kW.',k)
end
errorRMS = sqrt(mean((v-L.drv_v_des_kmh).^2));
targetKm = trapz(P.route(:,1),P.route(:,2))/3600;
fprintf('Scheduled distance %.3f km. The grade follows the scheduled time.\n',targetKm)
fprintf('Distance error %.2f m. Speed RMSE %.4f km/h. Gear changes %d. Peak motor speed %.0f rpm.\n', ...
    1000*(targetKm-distanceKm(end)),errorRMS,nnz(diff(gear)),max(L.hvs_EMD1_ACT_Motorspeed))
if distanceKm(end) < 0.99*targetKm
    warning('EVBus:IncompleteTrip','Bus fell short of the target. Check SOC and speed tracking. Timed grades no longer represent the actual location once the bus falls behind.')
end
fprintf('%d Excel entries checked, %d samples each. Distance %.3f km. Speed RMSE %.2f km/h. Final SOC %.3f%%.\n',numel(names),numel(t),distanceKm(end),errorRMS,L.HVB_SOC_Actl(end))
% Downsample only the plot. Workspace signals retain every time step.
idx = unique([1:ceil(numel(t)/15000):numel(t) numel(t)]);
t = t(idx)/3600;
v = v(idx);
regen = regen(idx);
friction = friction(idx);
I = I(idx);
for field = {'drv_v_des_kmh','HVB_MaxChrgCurr','HVB_MaxDischrgCurr','HVB_SOC_Actl'}
    L.(field{1}) = L.(field{1})(idx);
end
figure('Name','Stuttgart to Hamburg','Color','w','Position',[100 100 1000 720]);
tiledlayout(4,1,'TileSpacing','compact');
nexttile
plot(t,v,'LineWidth',1.7); hold on
plot(t,L.drv_v_des_kmh,'--','LineWidth',1.1)
ylabel('Speed (km/h)'); legend('Actual','Target','Location','northwest','Orientation','horizontal')
title(sprintf('Stuttgart to Hamburg     %.1f of %.1f km     %.2f km/h RMS error',distanceKm(end),targetKm,errorRMS))
nexttile
area(t,[regen friction]/1000,'EdgeColor','none')
ylabel('Braking (kN)'); legend('Driveline','Service','Location','northwest','Orientation','horizontal')
nexttile
plot(t,[I L.HVB_MaxChrgCurr L.HVB_MaxDischrgCurr],'LineWidth',1.2)
ylabel('Current (A)'); legend('Battery','Charge limit','Discharge limit','Location','eastoutside')
nexttile
plot(t,L.HVB_SOC_Actl,'LineWidth',1.6)
ylabel('SOC (%)'); xlabel('Time (h)')
ax = findall(gcf,'Type','axes');
set(ax,'XLim',[0 t(end)],'YGrid','on','Box','off')
linkaxes(ax,'x')
end

function result = lookupLimit(bms,prefix,L)
map.socPct = bms.([prefix '_Soc']);
map.tempC = bms.([prefix '_Temp']);
map.values = bms.([prefix '_Current']);
x = min(max(L.HVB_SOC_Actl,map.socPct(1)),map.socPct(end));
y = min(max(L.HVB_AvgCellTemp,map.tempC(1)),map.tempC(end));
result = interp2(map.socPct,map.tempC,map.values,x,y,'linear');
end

function result = packValue(charge,discharge,L,current)
result = zeros(size(current));
for mode = [false true]
    use = (current>0)==mode;
    if ~any(use), continue, end
    if mode, map = charge; else, map = discharge; end
    x = min(max(L.HVB_SOC_Actl(use),map.socPct(1)),map.socPct(end));
    y = min(max(L.HVB_AvgCellTemp(use),map.tempC(1)),map.tempC(end));
    result(use) = interp2(map.socPct,map.tempC,map.values,x,y,'linear');
end
end



