function overview=evRunOverview(L,P,k)
% Shared GUI and HTML evidence from full-resolution samples.
t=L.sec(:);
overview.cruise='Unknown';
activeKm='Unavailable';pedals='Unavailable';
if isfield(L,'sta_CCFlag')
    active=logical(L.sta_CCFlag(:));
    km=sum(diff(L.mec_veh_transPos(:)).*active(1:end-1))/1000;
    activeKm=sprintf('%.3f km',km);
    if isfield(P.ctrl.cpc,'cruiseEnabled')
        if P.ctrl.cpc.cruiseEnabled,overview.cruise='Enabled';else,overview.cruise='Disabled';end
    elseif any(active)
        overview.cruise='Active in log';
    end
    if any(active)
        pedals=sprintf('%d samples',nnz(active & (L.drv_AccPdl_pos~=0 | L.BrkPdlPosn_Cval~=0)));
    else
        pedals='No active samples';
    end
end
capacity=P.ctrl.bms.BMS_EOL_LimCellCpAh;
overview.capacityError=NaN;
capacityNote='BMS field only';
if isfield(P.phys.eess,'cell_capacity')
    overview.capacityError=abs(P.phys.eess.cell_capacity-capacity);
    capacityNote=sprintf('Physical capacity %.3g Ah per pack',P.phys.eess.cell_capacity);
end
overview.hasCable=isfield(L,'hvs_cables_WasteHeat_power');
cable='Unavailable';cableNote='No cable channel in this run';
if overview.hasCable
    cable=sprintf('%.4f kWh',k.cable);
    cableNote=sprintf('Peak %.3f kW',max(L.hvs_cables_WasteHeat_power));
    if isfield(P.phys.hvs,'cableResistance_Ohm')
        cableNote=sprintf('%s at %.3g mΩ equivalent resistance',cableNote,1000*P.phys.hvs.cableResistance_Ohm);
    end
end
overview.rows={
    'Terminal consumption',sprintf('%.2f kWh/100 km',k.consumption),sprintf('%.3f kWh over %.3f km',k.net,k.km)
    'Speed tracking',sprintf('%.3f km/h RMS',k.rmse),sprintf('Scheduled minus actual distance %.2f m',k.distanceError)
    'Cruise control',overview.cruise,['Active distance   ' activeKm]
    'Pedal input during cruise',pedals,'Expected zero with CPC cruise control'
    'Drive cable heat',cable,cableNote
    'Pack capacity',sprintf('%.3g Ah',capacity),capacityNote
    'Usable battery charge',sprintf('%.1f Ah',k.ah),sprintf('%g packs at %.1f%% state of health',P.phys.eess.HVBA_n,P.phys.eess.bat_soh)
    'Peak average cell temperature',sprintf('%.2f °C',k.temperature),sprintf('Final state of charge %.2f%%',k.endSOC)
    'Energy balance residual',sprintf('%.4f%%',k.balancePct),'Absolute imbalance relative to gross discharge'
    'Logging interval',sprintf('%.4g s',k.step),sprintf('%d samples over %.1f s',numel(t),t(end)-t(1))
};
end
