function evBusParameterUnits(data)
% Check workbook columns C:E before reading numeric values or displaying them.
spec={
    'ratio','sMP.ctrl.cpc.dep.iT sMP.global.mec_iDiffAxle sMP.phys.mec.mec_fRollCoeffOverall'
    'kg','sMP.global.mec_massVehicle_kg'
    'm','sMP.global.mec_rWheelDriven*0.001'
    'm²','sMP.phys.mec.aero.aeroCdA_m2'
    'm/s','rollV'
    's','dt logDt loadTau'
    'kg/m³','rho'
    'm/s²','g'
    's/m','kp'
    '1/m','ki'
    'fraction','iMax loadOn loadOff'
    'km/h','shift1 shift2 shiftHys'
    'N','brake'
    'J/K','heatCap'
    'W/K','cool'
    'rpm','shiftRPM sMP.phys.hvs.drvEmot.emot_nTab_1stD sMP.phys.mec.axle2.axleLoss_x_speedAxleOut_rpm'
    'Nm','sMP.phys.hvs.drvEmot.emot_trqMaxRow sMP.phys.hvs.drvEmot.emot_trqMinRow sMP.phys.hvs.drvEmot.emot_trqTab_2nd sMP.phys.hvs.gbx.inputTorque_Nm'
    'Nm','sMP.phys.mec.axle2.axleLoss_map_torqueAxleIn_Nm sMP.phys.mec.axle2.axleLoss_y_torqueAxleIn_Nm'
    'W','lossReserveW sMP.phys.hvs.drvEmot.emot_mot_pwrLoss sMP.phys.hvs.drvEmot.emot_inv_pwrLoss'
    'kW','driveKW regenKW brcPwrLim auxKW sMP.phys.hvs.gbx.powerLoss_kW logout.ENM_RecupPwrLim_Cval'
    '1','sMP.phys.hvs.gbx.gearNumber'
    'count','sMP.phys.eess.HVBA_n'
    'Ah,Ah','sMP.ctrl.bms.BMS_EOL_LimCellCpAh,sMP.phys.eess.cell_capacity'
    'Ω','sMP.phys.hvs.cableResistance_Ohm'
    'V','sMP.phys.hvs.drvEmot.emot_vltTab_3rdD sMP.phys.eess.ocvCharge sMP.phys.eess.ocvDischarge'
    'Ω','sMP.phys.eess.resChaTab sMP.phys.eess.resDchTab'
    'A','sMP.ctrl.bms.ChargeLimit_Current sMP.ctrl.bms.DischargeLimit_Current'
    '°C','sMP.phys.eess.Temp_init sMP.phys.eess.tempOcvChaTab sMP.phys.eess.tempOcvDchTab sMP.phys.eess.tempReChaTab sMP.phys.eess.tempReDchTab sMP.ctrl.bms.ChargeLimit_Temp sMP.ctrl.bms.DischargeLimit_Temp'
    '%','sMP.phys.eess.SOC_init sMP.phys.eess.bat_soh sMP.phys.eess.socOcvChaTab sMP.phys.eess.socOcvDchTab sMP.phys.eess.socReChaTab sMP.phys.eess.socReDchTab sMP.ctrl.bms.ChargeLimit_Soc sMP.ctrl.bms.DischargeLimit_Soc'
};
named=cellfun(@ischar,data(:,1));
data(named,1)=regexprep(data(named,1),'\s*,\s*',',');
[~,used]=evBusMetadata(data);
for j=1:size(spec,1)
    for key=strsplit(spec{j,2})
        row=find(strcmp(data(:,1),key{1}));
        assert(isscalar(row),'Missing or duplicate parameter %s.',key{1})
        assert(isequal(regexprep(strtrim(string(data{row,3})),'\s*,\s*',','),string(spec{j,1})), ...
            'Expected %s for %s. Check Excel column E.',spec{j,1},key{1})
        used(row)=true;
    end
end
unknown=find(~used & cellfun(@ischar,data(:,1)),1);
if ~isempty(unknown),error('Unmapped workbook parameter %s.',data{unknown,1}),end
end
