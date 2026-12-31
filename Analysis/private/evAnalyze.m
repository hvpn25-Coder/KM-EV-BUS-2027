function R=evAnalyze(L,P,c,modelDir)
% All energies use the original time vector. Reduce only the chart payload.
assert(isstruct(L)&&isscalar(L)&&isstruct(P)&&isscalar(P),'Expected scalar logout and sMP structures.')
R.fields=fieldnames(L);
R.notes={};
if ~isfield(L,'HVB_AvgCellTemp')
    if isfield(L,'eess_T_CellAvg'),L.HVB_AvgCellTemp=L.eess_T_CellAvg;
    else,L.HVB_AvgCellTemp=L.eess_average_Temperature;end
end
t=double(L.sec(:));n=numel(t);
assert(n>=2 && all(isfinite(t)) && all(diff(t)>0),'Time must be finite, strictly increasing and free of duplicates.')
for name=fieldnames(L)'
    x=L.(name{1});
    assert((isnumeric(x)||islogical(x))&&isreal(x)&&isvector(x)&&numel(x)==n&&all(isfinite(x)), ...
        'Invalid type, length or nonfinite samples in logout.%s.',name{1})
    L.(name{1})=double(x(:));
end
rawLog=L;
L=evDriverNames(L);
if ~ismember('HVB_AvgCellTemp',R.fields),rawLog=rmfield(rawLog,'HVB_AvgCellTemp');end
% Keep historical MAT files readable. All energy calculations use kW.
% Old logs also stored m/s, m and kW. Only the Excel expressions changed units.
for field=[{'mec_veh_transVel','mec_veh_transPos','mec_veh_FiGradeRes_info'},cellstr(compose('pne_brk_Axle%d_BrakingPower',1:4))]
    key=field{1};
    if ~isfield(L,key)
        legacy=strrep(strrep(key,'pne_brk_Axle','pne_brake_Axle'),'FiGradeRes','FiGradesRes');
        old=find(strcmpi(R.fields,legacy));
        assert(isscalar(old),'Missing or ambiguous logout.%s',key)
        L.(key)=L.(R.fields{old});
    end
end
if ~isfield(L,'hvs_zfCetrax_gbxOut_rotSpeed')
    L.hvs_zfCetrax_gbxOut_rotSpeed=L.hvs_zfCetrax_gbxOut_rotspeed;
    R.notes{end+1}='Read the legacy gearbox output speed spelling in rad/s.';
end
if ~isfield(L,'hvs_zfCetrax_gbx_pwrLoss_info')
    if isfield(L,'hvs_zfCetrax_gbx_PwrLoss_info')
        L.hvs_zfCetrax_gbx_pwrLoss_info=L.hvs_zfCetrax_gbx_PwrLoss_info;
        R.notes{end+1}='Read the legacy gearbox loss spelling in kW.';
    else
        L.hvs_zfCetrax_gbx_pwrLoss_info=zeros(n,1);
        R.notes{end+1}='No gearbox loss recorded. Assumed the original ideal gearbox for energy accounting.';
    end
end
aliasError=0;
if isfield(L,'hvs_zfCetrax_drive_emot_voltage') && isfield(L,'eess_PresBatVolt')
    aliasError=max(abs(L.hvs_zfCetrax_drive_emot_voltage-L.eess_PresBatVolt));
end
for motor=1:2
    prefix=sprintf('hvs_EMD%d_',motor);
    pairs={[prefix 'ACT_DcLinkPower'],[prefix 'DC_kW'],.001; ...
        sprintf('hvs_zfCetrax_em%d_pwrLoss',motor),[prefix 'MotorLoss_W'],1000; ...
        sprintf('hvs_zfCetrax_em%d_trq',motor),[prefix 'ACT_Torque_Nm'],1; ...
        sprintf('hvs_zfCetrax_em%d_rotSpeed',motor),[prefix 'ACT_Motorspeed'],30/pi};
    for pair=1:size(pairs,1)
        src=pairs{pair,1};dst=pairs{pair,2};
        if ~isfield(L,src),continue,end
        converted=L.(src)*pairs{pair,3};
        if isfield(L,dst)
            aliasError=max(aliasError,max(abs(L.(dst)-converted)));
        end
        if pair<3 || ~isfield(L,dst),L.(dst)=converted;end
    end
    amps=sprintf('hvs_zfCetrax_pe%d_curDC',motor);
    if isfield(L,amps)&&isfield(L,'hvs_zfCetrax_drive_emot_voltage')
        watts=L.(amps).*L.hvs_zfCetrax_drive_emot_voltage;
        aliasError=max(aliasError,max(abs(watts/1000-L.([prefix 'DC_kW']))));
    end
end
R.route=evRoute(P,modelDir);
R.stopReview=evStopReview(L,P,c);
% Normalize legacy mechanical fields only in the analysis copy.
if ~isfield(P.phys.mec.aero,'aeroCdA_m2')
    P.phys.mec.aero.aeroCdA_m2=P.phys.mec.aero.aeroCDA_m2;
end
if ~isfield(P.phys.mec,'mec_fRollCoeffOverall')
    P.phys.mec.mec_fRollCoeffOverall=P.phys.mec.wheel1.fRollCoeff;
end
R.parameters=rmfield(P,'route');
if isfield(R.parameters,'bdry'),R.parameters=rmfield(R.parameters,'bdry');end
B=P.phys.eess;G=P.global;A=P.phys.mec.axle2;
mass=G.mec_massVehicle_kg;radius=G.mec_rWheelDriven*.001;ratio=G.mec_iDiffAxle;
packs=B.HVBA_n;ah=P.ctrl.bms.BMS_EOL_LimCellCpAh*packs*B.bat_soh/100;
assert(all([mass radius ah ratio]>0),'Nonpositive mass, radius, capacity or axle ratio.')
E=@(p)trapz(t,p)/3600;
sec=@(mask)trapz(t,double(mask));
rmsv=@(x)sqrt(trapz(t,x.^2)/(t(end)-t(1)));
pct=@(v,w)100*v./positive(w);
S.time=t;S.km=(L.mec_veh_transPos-L.mec_veh_transPos(1))/1000;
assert(all(diff(S.km)>=-1e-8),'Reversing or non-monotonic position is unsupported.')
v=L.mec_veh_transVel;S.speed=v*3.6;S.target=L.drv_v_des_kmh;S.error=S.target-S.speed;
S.grade=L.env_road_slope_pct;S.ambient=L.env_Temperature;
if isfield(P,'distanceMode') && P.distanceMode
    S.stopRequest=L.env_stopRequest;
    S.dwell=L.s_StopTime;
    R.route.completed=logical(L.env_routeComplete(end));
end
S.accel=L.mec_veh_transAcc;S.jerk=gradient(S.accel,t);
S.pedal=L.drv_AccPdl_pos*100;S.brake=L.BrkPdlPosn_Cval*100;
S.brakeDemand=S.brake;
if isfield(L,'cpc_CCBrakeReq'),S.brakeDemand=S.brake+100*L.cpc_CCBrakeReq;end
if isfield(L,'sta_CCFlag')
    S.cruise=L.sta_CCFlag;
    S.ccSpeed=L.drv_CCSetSpeed_kmh;
end
S.current=L.eess_PresBatCur;S.voltage=L.eess_PresBatVolt;S.soc=L.HVB_SOC_Actl;
S.temp=L.HVB_AvgCellTemp;S.ocv=L.HVB_PackOCV_V;S.resistance=L.HVB_PackResistance_Ohm;
S.charge=L.HVB_MaxChrgCurr;S.discharge=L.HVB_MaxDischrgCurr;
S.battery=-S.current.*S.voltage/1000;S.heat=packs*L.HVB_PackLoss_W/1000;
S.aux=L.hvs_dcLink_aux_current.*S.voltage/1000;
S.resistor=zeros(n,1);
if isfield(L,'hvs_BRC_ACT_PowerCh1_kW')
    S.resistor=L.hvs_BRC_ACT_PowerCh1_kW;
elseif isfield(P,'brcPwrLim')
    error('Missing brake resistor signal logout.hvs_BRC_ACT_PowerCh1_kW.')
end
S.chargeMargin=S.charge-S.current;S.driveMargin=S.current-S.discharge;
S.chargeKW=S.charge.*S.voltage/1000;S.driveKW=-S.discharge.*S.voltage/1000;
S.cRate=abs(S.current)/ah;
S.util=100*max(S.current./max(S.charge,eps),-S.current./max(-S.discharge,eps));
S.gear=L.hvs_zfCetrax_gbx_gearAct;S.ratio=L.hvs_zfCetrax_gbx_gearRatio;
S.rpm=L.hvs_EMD1_ACT_Motorspeed;w=S.rpm*pi/30;
S.request=L.CmdTrq_Req_PTIce1;S.upper=L.MaxAvlEmot1Trq_Cval;S.lower=L.MinAvlEmot1Trq_Cval;
S.cpcDrive=L.ENM_TracPwrLim_Cval;S.cpcRegen=-L.ENM_RecupPwrLim_Cval;
S.torque=L.hvs_EMD1_ACT_Torque_Nm+L.hvs_EMD2_ACT_Torque_Nm;
S.motorMax=L.hvs_zfCetrax_em1_trqPotential_max+L.hvs_zfCetrax_em2_trqPotential_max;
S.motorMin=L.hvs_zfCetrax_em1_trqPotential_min+L.hvs_zfCetrax_em2_trqPotential_min;
S.reserve=S.upper-S.torque;S.powerReserve=S.reserve.*w/1000;
S.shaft=S.torque.*w/1000;
S.dc=L.hvs_EMD1_DC_kW+L.hvs_EMD2_DC_kW;
S.motor=(L.hvs_EMD1_MotorLoss_W+L.hvs_EMD2_MotorLoss_W)/1000;
S.inverter=(L.hvs_EMD1_InverterLoss_W+L.hvs_EMD2_InverterLoss_W)/1000;
S.gearbox=L.hvs_zfCetrax_gbxOut_torque;
S.gearOmega=L.hvs_zfCetrax_gbxOut_rotSpeed;
S.gearLoss=L.hvs_zfCetrax_gbx_pwrLoss_info;
S.gearPower=S.gearbox.*S.gearOmega/1000;
S.wheelN=L.mec_veh_FWheelTraction_info;S.wheel=S.wheelN.*v/1000;
S.airN=L.mec_veh_FiAirDrag_info;S.gradeN=L.mec_veh_FiGradeRes_info;
S.rollN=zeros(n,1);S.serviceN=S.rollN;S.friction=S.rollN;
for j=1:4
    S.rollN=S.rollN+L.(sprintf('mec_brk_Wheel%d_TiLossRollRes_info',j))/radius;
    for side={'left','right'}
        S.serviceN=S.serviceN-L.(sprintf('pne_brk_Axle%d_%s_torque',j,side{1}))/radius;
    end
    S.friction=S.friction+L.(sprintf('pne_brk_Axle%d_BrakingPower',j));
end
S.rolling=S.rollN.*v/1000;S.drag=S.airN.*v/1000;S.climb=S.gradeN.*v/1000;
S.inertia=mass*S.accel;
S.axle=L.mec_axle_PowerLoss_kW;S.outRPM=L.mec_axle_SpeedOut_RPM;
S.outTorque=L.mec_axle_TorqueOut_Nm;S.lossNm=L.mec_axle_TorqueLoss_Nm;
S.regen=max(-S.wheel,0);S.braking=S.regen+S.friction;
S.required=S.inertia+S.gradeN+S.rollN+S.airN+S.serviceN;
S.forceError=S.wheelN-S.required;
availableTorque=(S.upper-1000*evGearLoss(P,S.rpm,S.upper,S.gear)./max(w,1e-6)).*S.ratio;
S.available=(availableTorque*ratio-axleLoss(A,availableTorque,S.outRPM))/radius;
S.forceMargin=S.available-S.required;
S.cable=zeros(n,1);
if isfield(L,'hvs_cables_WasteHeat_power')
    S.cable=L.hvs_cables_WasteHeat_power;
elseif isfield(P.phys.hvs,'cableResistance_Ohm')
    error('Missing logout.hvs_cables_WasteHeat_power.')
end
S.dcError=S.battery-S.aux-S.resistor-S.dc-S.cable;
S.driveError=S.dc-S.motor-S.inverter-S.shaft;
S.axleError=S.gearPower-S.axle-S.wheel;
S.net=cumtrapz(t,S.battery)/3600;
S.kinetic=mass*(v.^2-v(1)^2)/7.2e6;
S.residual=S.net-cumtrapz(t,S.aux+S.resistor+S.cable+S.motor+S.inverter+S.gearLoss+S.axle+S.friction+S.drag+S.rolling+S.climb)/3600-S.kinetic;
S.altitude=cumtrapz(t,S.gradeN.*v)/(mass*P.g);
S.sag=S.ocv-S.voltage;
S.thermalOut=packs*P.cool*(S.temp-S.ambient)/1000;
S.dcCapture=max(-S.dc-S.cable,0);
S.loss=S.cable+S.motor+S.inverter+S.gearLoss+S.axle+S.heat;
K.samples=n;K.duration=t(end)-t(1);K.km=S.km(end);K.step=median(diff(t));
K.targetKm=trapz(P.route(:,1),P.route(:,2))/3600;
if isfield(S,'stopRequest'),K.targetKm=P.bdry.env.road.m_Way(end)/1000;end
K.distanceError=1000*(K.targetKm-K.km);K.completion=pct(K.km,K.targetKm);
K.avg=3600*K.km/K.duration;K.peak=max(S.speed);
K.ambientMin=min(S.ambient);K.ambientMax=max(S.ambient);
K.gradeMax=max(S.grade);K.gradeMin=min(S.grade);
K.up=sum(max(diff(S.altitude),0));K.down=sum(max(-diff(S.altitude),0));
K.rise=S.altitude(end);K.ascentPerKm=K.up/positive(K.km);
moving=S.speed>c.stopSpeedKmh;K.moving=sec(moving);K.stopped=sec(~moving);
[~,~,dwell]=evSegments(t,~moving,c.minStopSeconds);K.stops=numel(dwell);
K.stopDuration=mean(dwell);K.stopsPerKm=K.stops/positive(K.km);
K.movingSpeed=K.km*3600/positive(K.moving);
K.rmse=rmsv(S.error);K.mae=sec(abs(S.error))/K.duration;
K.deficit=max(S.error);K.overshoot=-min(S.error);
K.p95=quant(abs(S.error),.95);K.tracking=pct(sec(abs(S.error)<=c.speedTolerance),K.duration);
K.jerk=rmsv(S.jerk);K.maxJerk=max(abs(S.jerk));K.maxAccel=max(S.accel);K.decel=-min(S.accel);
K.fullThrottle=sec(S.pedal>=99);K.fullBrake=sec(S.brake>=99);
K.startSOC=S.soc(1);K.endSOC=S.soc(end);K.socUse=S.soc(1)-S.soc(end);
K.temperature=max(S.temp);K.tempRise=S.temp(end)-S.temp(1);K.minTemp=min(S.temp);
K.maxCharge=max([0;S.current]);K.maxDraw=max([0;-S.current]);K.rmsCurrent=rmsv(S.current);
K.minVoltage=min(S.voltage);K.maxVoltage=max(S.voltage);K.sag=max(S.sag);K.recovery=max(-S.sag);
K.peakCRate=max(S.cRate);K.meanCRate=sec(S.cRate)/K.duration;K.ah=ah;
amp=evSummary(t,-S.current);K.disAh=amp.draw;K.chgAh=amp.returned;
K.cycles=(K.disAh+K.chgAh)/(2*ah);
K.currentUtil=max(S.util);K.lowDriveMargin=min(S.driveMargin);K.lowChargeMargin=min(S.chargeMargin);
K.nearDraw=sec(S.current<0 & S.util>=100*c.nearLimit);
K.nearCharge=sec(S.current>0 & S.util>=100*c.nearLimit);
K.currentViolation=max([0;-S.driveMargin;-S.chargeMargin]);
K.maxBatt=max(S.battery);K.maxRegen=max(-S.battery);
K.maxDrive=max(S.shaft);K.maxRecovery=max(-S.shaft);
K.maxTorque=max(S.torque);K.minTorque=min(S.torque);K.rmsTorque=rmsv(S.torque);
K.rmsPower=rmsv(S.shaft);K.maxRPM=max(S.rpm);
K.peakMotorLoss=max(S.motor);K.peakInvLoss=max(S.inverter);K.peakAxleLoss=max(S.axle);
K.resistor=E(S.resistor);K.peakResistor=max(S.resistor);K.resistorTime=sec(S.resistor>1e-6);
K.peakHeat=max(S.heat);K.peakAux=max(S.aux);K.meanAux=E(S.aux)*3600/K.duration;
K.peakTorqueUse=100*max(max(S.torque./max(S.motorMax,eps),-S.torque./max(-S.motorMin,eps)));
K.peakPowerUse=100*max(S.shaft)/(2*P.driveKW);
K.tractionSeconds=sec(S.shaft>c.minimumPowerKW);K.regenSeconds=sec(S.shaft<-c.minimumPowerKW);
K.minReserve=min(S.reserve);K.minForceReserve=min(S.forceMargin);
K.upshifts=nnz(diff(S.gear)>0);K.downshifts=nnz(diff(S.gear)<0);
K.shifts=K.upshifts+K.downshifts;K.shiftsPerKm=K.shifts/positive(K.km);
K.maxAccelGrade=max([NaN;S.grade(moving & S.accel>=0)],[],'omitnan');
asc=S.grade>1 & moving;K.hillSpeed=sec(S.speed.*asc)/positive(sec(asc));
K.hillPower=max([NaN;S.shaft(asc)],[],'omitnan');
pow=evSummary(t,S.battery);K.draw=pow.draw;K.returned=pow.returned;K.net=pow.net;
for key={'heat','cable','motor','inverter','axle','friction','rolling','drag','climb','aux','regen','braking','thermalOut'}
    K.(key{1})=E(S.(key{1}));
end
K.gearLoss=E(S.gearLoss);K.gearPeak=max(S.gearOmega);
R.gearSummary=evGearSummary(L,P);
K.gearMapError=R.gearSummary.mapError;
K.gearPeakLoss=max(S.gearLoss);
K.gearTractionLoss=E(S.gearLoss.*(S.shaft>=0));
K.gearRegenLoss=K.gearLoss-K.gearTractionLoss;
K.gearDriveEfficiency=pct(E(max(S.gearPower,0)),E(max(S.shaft,0)));
K.gearRegenEfficiency=pct(E(max(-S.shaft,0)),E(max(-S.gearPower,0)));
K.gearResidual=max(abs(S.shaft-S.gearLoss-S.gearPower));
K.gearSpeedError=max(abs(S.gearOmega.*S.ratio-w));
K.kinetic=S.kinetic(end);K.stored=K.net+K.heat;K.losses=K.cable+K.motor+K.inverter+K.gearLoss+K.axle;
K.climbing=E(max(S.climb,0));K.descending=E(max(-S.climb,0));
K.residual=S.residual(end);K.balancePct=pct(abs(K.residual),K.draw);
K.thermalStored=packs*P.heatCap*K.tempRise/3.6e6;
K.thermalResidual=K.heat-K.thermalOut-K.thermalStored;
K.perKm=K.net/positive(K.km);K.consumption=100*K.perKm;K.whkm=1000*K.perKm;
K.mileage=K.km/positive(K.net);K.tonneKm=K.whkm/(mass/1000);K.passengerKm=K.whkm/positive(c.passengers);
K.auxPerKm=K.aux/positive(K.km);K.auxShare=pct(K.aux,K.net);K.idleAux=E(S.aux.*~moving);
K.movingAux=K.aux-K.idleAux;K.throughput=K.draw+K.returned;
K.energyWindow=ocvEnergy(B,ah,c.socFloor,c.socCeiling,S.temp(1));
K.energyRemaining=ocvEnergy(B,ah,c.socFloor,max(c.socFloor,K.endSOC),S.temp(end));
K.range=K.energyWindow*K.km/positive(K.stored);K.remaining=K.energyRemaining*K.km/positive(K.stored);
K.auxRange=(K.energyWindow*K.km/positive(K.stored-K.aux))-K.range;
K.electrical=E(max(S.dc+S.cable,0));K.elecRecovery=E(S.dcCapture);
K.mechanical=E(max(S.shaft,0));K.mechRecovery=E(max(-S.shaft,0));K.wheel=E(max(S.wheel,0));
K.auxRecovered=E(min(S.aux,S.dcCapture));K.regenShare=pct(K.regen,K.braking);
K.capture=pct(K.returned,K.braking);K.regenEfficiency=pct(K.returned,K.regen);
K.driveEff=pct(K.mechanical,K.electrical);K.recoveryEff=pct(K.elecRecovery,K.mechRecovery);
K.axleEff=pct(K.wheel,E(max(S.gearPower,0)));
K.efficiency=pct(K.wheel,E(S.battery.*(S.shaft>0)));
K.forceResidual=max(abs(S.forceError(moving)),[],'omitnan');if isempty(K.forceResidual),K.forceResidual=NaN;end
K.dcResidual=max(abs(S.dcError));K.driveResidual=max(abs(S.driveError));K.axleResidual=max(abs(S.axleError));
K.timeError=max(abs(diff(t)-P.logDt));K.routeGap=P.route(end,1)-t(end);
K.torqueViolation=max([0;S.torque-S.motorMax;S.motorMin-S.torque]);
K.controlError=max(abs(S.torque-max(S.lower,min(S.request,S.upper))));
K.gearError=nnz(~ismember(S.gear,1:numel(P.ctrl.cpc.dep.iT)));
K.badSOC=nnz(S.soc<0|S.soc>100);K.badVoltage=nnz(S.voltage<=0);
K.aliasError=aliasError;
% The drive DC-link logging revision changed SysLossPwr from kW to W.
heatAlias=S.heat;
if isfield(L,'hvs_EMD1_ACT_DcLinkPower')
    heatAlias=1000*S.heat;
elseif isfield(L,'eess_BatHW_P_SysLossPwr')
    R.notes{end+1}='Legacy log. Battery SysLossPwr is in kW in this run.';
end
systemPower=-1000*S.battery;
if evLegacyBatteryPower(L)
    systemPower=-S.battery;
    R.notes{end+1}='Legacy log. Battery SysPwr is in kW in this run.';
end
checks={'HVB_Pwr_Cval',-S.battery;'eess_BatHW_P_SysPwr',systemPower; ...
    'HVB_Curr_Cval',S.current;'eess_average_Temperature',S.temp;'eess_T_CellAvg',S.temp; ...
    'eess_wasteHeat_power',S.heat;'eess_BatHW_P_SysLossPwr',heatAlias};
for j=1:size(checks,1)
    if isfield(L,checks{j,1}),K.aliasError=max(K.aliasError,max(abs(L.(checks{j,1})-checks{j,2})));end
end
if ~isfield(L,'HVB_Pwr_Cval'),R.notes{end+1}='Legacy log. Battery power and total heat reconstructed from I, V and per-pack heat.';end
R.parts=cell(2,1);
for j=1:2
    key=sprintf('hvs_EMD%d_',j);
    tq=L.([key 'ACT_Torque_Nm']);sh=tq.*w/1000;
    ac=sh+L.([key 'MotorLoss_W'])/1000;dc=L.([key 'DC_kW']);
    tr=sh>c.minimumPowerKW;re=sh<-c.minimumPowerKW;
    R.parts{j}=[max(tq) min(tq) rmsv(tq) max(sh) rmsv(sh) E(ac-sh) E(dc-ac) ...
        pct(E(sh.*tr),E(ac.*tr)) pct(E(ac.*tr),E(dc.*tr)) ...
        pct(E(-ac.*re),E(-sh.*re)) pct(E(-dc.*re),E(-ac.*re))];
end
S.eta=NaN(n,1);tr=S.shaft>c.minimumPowerKW;re=S.shaft<-c.minimumPowerKW;
S.eta(tr)=100*S.shaft(tr)./S.dc(tr);S.eta(re)=100*S.dc(re)./S.shaft(re);
K.lowEfficiency=sec(S.eta<c.lowEfficiencyPct);
[R,ix]=evDetail(R,S,P,c,K);
R.overview=evRunOverview(L,P,R.k);
try
    [R.signalRows,R.native]=evSignalReview(rawLog,modelDir,ix,P);
catch err
    R.signalRows={};R.native=struct;
    R.notes{end+1}=['Signal catalogue unavailable. ' err.message];
end
end

function y=positive(x)
y=x;y(y<=0)=NaN;
end
function x=quant(v,p)
v=sort(v);x=v(ceil(p*numel(v)));
end
function e=ocvEnergy(b,ah,lo,hi,temp)
t=b.tempOcvDchTab;q=b.socOcvDchTab;
if lo<q(1)||hi>q(end)||temp<t(1)||temp>t(end),e=NaN;return,end
x=unique([lo;q(q>lo & q<hi);hi]);
if isscalar(x),e=0;return,end
v=interp2(q,t,b.ocvDischarge,x,temp*ones(size(x)));
e=trapz(x,v)*ah/1e5;
end
function a=axleLoss(A,t,rpm)
x=A.axleLoss_x_speedAxleOut_rpm;y=A.axleLoss_y_torqueAxleIn_Nm;
a=interp2(x,y,A.axleLoss_map_torqueAxleIn_Nm,min(max(x),max(min(x),rpm)),min(max(y),max(min(y),t)));
end
