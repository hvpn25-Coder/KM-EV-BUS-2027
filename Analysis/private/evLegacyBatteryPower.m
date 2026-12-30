function legacy=evLegacyBatteryPower(L)
% Earlier MAT files stored both battery power channels in kW.
legacy=false;
if ~isfield(L,'eess_BatHW_P_SysPwr') || ~isfield(L,'eess_PresBatCur') || ~isfield(L,'eess_PresBatVolt')
    return
end
watts=double(L.eess_PresBatCur(:)).*double(L.eess_PresBatVolt(:));
recorded=double(L.eess_BatHW_P_SysPwr(:));
legacy=any(abs(watts)>1e-6) && all(abs(recorded-watts/1000)<1e-7);
end
