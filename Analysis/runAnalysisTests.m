function runAnalysisTests(inputs)
% Check the analysis against analytic cases and selected saved runs.
root=fileparts(mfilename('fullpath'));
model=fullfile(fileparts(root),'Modeling');
if nargin==0
    inputs=evFindRuns(fullfile(fileparts(root),'Simulation'));
end
inputs=cellstr(string(inputs));
assert(~isempty(inputs),'Supply at least one complete saved run.')
z=evSummary([0;3600],[-2;2]);
assert(z.net==0 && z.draw==.5 && z.returned==.5)
z=evSummary([0;1800;7200],[4;4;4]);
assert(z.net==8 && z.draw==8 && z.returned==0)
z=evSummary([0;3600],[-3;-3]);
assert(z.net==-3 && z.draw==0 && z.returned==3)
[a,b,len]=evSegments((0:5)',[true false true true true false],2);
assert(a==3 && b==5 && len==3)
cfg=jsondecode(fileread(fullfile(root,'Config','analysis.json')));
% A missed first stop must not take the next stop's measured position.
plan.route=[(0:8)' [0;3.6;0;0;3.6;3.6;0;0;0]];
plan.logDt=1;
obs.sec=(0:8)';obs.mec_veh_transVel=[0;1;1;1;1;1;0;0;0];
obs.mec_veh_transPos=[0;0;1;2;3;4;5;5;5];
review=evStopReview(obs,plan,cfg);
assert(review.planned==2 && review.observed==1 && strcmp(review.rows{1,end},'Missed'))
assert(review.rows{2,3}==5 && review.rows{2,6}==2 && review.rows{2,8}==2)
targetFile=fullfile(root,'Config','EngineeringTargets.xlsx');
defaults=evTargets(targetFile);
assert(numel(fieldnames(defaults))==8)
override=evTargets(targetFile,struct('capture',NaN,'rmse',0));
assert(isnan(override.capture)&&override.rmse==0)
expectError(@()evTargets(targetFile,struct('capture',101)),'percentages')
[~,j]=min(cellfun(@(x)getfield(dir(x),'bytes'),inputs));
x=load(inputs{j},'logout','sMP');
L=x.logout;P=x.sMP;
bad=L;bad.sec(2)=bad.sec(1);
expectError(@()evAnalyze(bad,P,cfg,model),'strictly increasing')
bad=L;bad.eess_PresBatCur(1)=NaN;
expectError(@()evAnalyze(bad,P,cfg,model),'nonfinite')
bad=L;bad.eess_PresBatVolt(end)=[];
expectError(@()evAnalyze(bad,P,cfg,model),'length')
bad=rmfield(L,'eess_PresBatVolt');
expectError(@()evAnalyze(bad,P,cfg,model),'eess_PresBatVolt')
bad=L;bad.eess_average_Temperature=L.HVB_AvgCellTemp+1;
r=evAnalyze(bad,P,cfg,model);assert(abs(r.k.aliasError-1)<1e-8)
bad.eess_average_Temperature=L.HVB_AvgCellTemp;
r=evAnalyze(rmfield(bad,'HVB_AvgCellTemp'),P,cfg,model);
assert(r.k.temperature==max(L.HVB_AvgCellTemp))
bad=L;bad.eess_T_CellAvg=L.HVB_AvgCellTemp+2;
r=evAnalyze(bad,P,cfg,model);assert(abs(r.k.aliasError-2)<1e-8)
clear x bad r L P
out=tempname;mkdir(out)
missing=fullfile(out,'missing.mat');
expectError(@()evBusReport(missing,out),'File not found')
[file,runs]=evBusReport([inputs(:);{missing}],out);
cleanup=onCleanup(@()removeTest(file,out));
assert(numel(runs)==numel(inputs))
html=fileread(file);
assert(~contains(html,'"consumption":[]'))
assert(contains(html,['"targets":' jsonencode(defaults)]))
assert(contains(html,'Run overview') && contains(html,'Drive cable heat'))
assert(contains(html,'missing.mat') && contains(html,'Terminal energy waterfall') && ~contains(html,'/*DATA*/'))
for i=1:numel(inputs)
    x=load(inputs{i},'logout','sMP');L=evDriverNames(x.logout);k=runs{i}.k;
    P=x.sMP;
    overview=runs{i}.overview;
    assert(size(overview.rows,2)==3 && overview.hasCable==isfield(L,'hvs_cables_WasteHeat_power'))
    if isfield(L,'eess_T_CellAvg')
        assert(isequal(L.eess_T_CellAvg,L.HVB_AvgCellTemp,L.eess_average_Temperature))
    end
    if isfield(L,'sta_CCFlag')
        r=P.bdry.env.road;
        flag=interp1(r.m_Way,r.sta_CCFlag,min(L.m_Way,r.m_Way(end)),'previous');
        if isfield(L,'cpc_CCBrakeReq')
            flag=flag.*P.ctrl.cpc.cruiseEnabled;
            assert(all(L.drv_AccPdl_pos(flag==1)==0 & L.BrkPdlPosn_Cval(flag==1)==0))
            assert(all(L.cpc_CCBrakeReq(flag==0)==0 & L.cpc_CCTractionReq(flag==0)==0))
            assert(k.brakeMismatch<1e-5)
        end
        assert(isequal(flag,L.sta_CCFlag) && all(flag(L.s_StopTime>0)==0))
        assert(all(L.drv_v_des_kmh(flag==1)==L.drv_CCSetSpeed_kmh(flag==1)))
    end
    review=runs{i}.stopReview;
    assert(strcmp(review.mode,evRouteMode(P)))
    if isfield(P,'bdry') && isfield(P.bdry.env,'timedHold')
        dwell=L.s_StopTime>0;
        assert(all(abs(L.mec_veh_transVel(dwell))*3.6<=1e-6),'Vehicle creep during dwell.')
        assert(review.movingDwells==0 && review.dwellTravel<1e-6)
        assert(all(L.env_stopRequest(dwell)==1 & L.drv_AccPdl_pos(dwell)==0))
    end
    for row=1:review.planned
        vals=cell2mat(review.rows(row,2:9));
        if isnan(vals(2)),continue,end
        assert(abs(vals(2)-vals(1)-vals(3))<1e-8 && abs(vals(5)-vals(4)-vals(6))<1e-8)
        assert(vals(7)>=0 && vals(7)<=vals(5)+1e-8)
    end
    if isfield(P,'distanceMode') && P.distanceMode
        road=P.bdry.env.road;
        station=min(L.mec_veh_transPos,road.m_Way(end));
        assert(max(abs(station-L.m_Way))<1e-7 && k.sourceMismatch<1e-6)
        assert(max(abs(interp1(road.m_Way,road.pct_Slope,station)-L.pct_Slope))<1e-6)
        assert(all(L.mec_veh_transVel(L.s_StopTime>0)<1e-6))
        if L.env_routeComplete(end)
            stops=P.bdry.env.stops;
            for id=1:stops.count
                dwell=L.env_stopIndex==id & L.s_StopTime>0;
                assert(abs(nnz(dwell)*P.logDt-stops.duration(id))<=P.logDt+P.dt)
            end
        end
    end
    if isfield(L,'mec_veh_transVel') && isfield(P,'rollV')
        v=L.mec_veh_transVel;
        normal=P.global.mec_massVehicle_kg*P.g*cos(atan(L.env_road_slope_pct/100));
        mec=runs{i}.parameters.phys.mec;
        drag=0.5*P.rho*mec.aero.aeroCdA_m2.*v.^2;
        assert(max(abs(drag-L.mec_veh_FiAirDrag_info))<1e-6,'Drag force mismatch.')
        assert(abs(trapz(L.sec,drag.*v)/3.6e6-k.drag)<1e-7,'Drag energy mismatch.')
        force=mec.mec_fRollCoeffOverall*normal.*min(1,v/P.rollV);
        assert(abs(trapz(L.sec,force.*v)/3.6e6-k.rolling)<1e-7,'Rolling energy mismatch.')
    end
    if isfield(L,'hvs_cables_WasteHeat_power')
        assert(P.phys.eess.cell_capacity==P.ctrl.bms.BMS_EOL_LimCellCpAh)
        cableA=L.hvs_zfCetrax_pe1_curDC+L.hvs_zfCetrax_pe2_curDC;
        heat=cableA.^2*P.phys.hvs.cableResistance_Ohm/1000;
        assert(max(abs(heat-L.hvs_cables_WasteHeat_power))<1e-8)
        assert(abs(k.cable-trapz(L.sec,heat)/3600)<1e-7)
    end
    if isfield(L,'hvs_BRC_ACT_PowerCh1_kW')
        dump=L.hvs_BRC_ACT_PowerCh1_kW;
        assert(abs(trapz(L.sec,dump)/3600-k.resistor)<1e-7 && max(dump)==k.peakResistor)
        assert(all(dump>=0 & dump<=runs{i}.parameters.brcPwrLim))
    else
        assert(k.resistor==0 && k.peakResistor==0)
    end
    power=-double(L.eess_PresBatCur(:)).*double(L.eess_PresBatVolt(:));
    energy=sum(diff(double(L.sec(:))).*(power(1:end-1)+power(2:end)))/7200000;
    if isfield(L,'mec_veh_transPos'),pos=L.mec_veh_transPos;else,pos=L.mec_veh_transpos;end
    distance=double(pos(end))-double(pos(1));
    if isfield(L,'mec_veh_transVel')
        assert(abs(max(L.mec_veh_transVel)*3.6-k.peak)<1e-7)
        brakePower=zeros(size(L.sec));
        for axle=1:4
            key=sprintf('pne_brk_Axle%d_BrakingPower',axle);
            if ~isfield(L,key),key=sprintf('pne_brake_Axle%d_BrakingPower',axle);end
            brakePower=brakePower+L.(key);
        end
        assert(abs(trapz(L.sec,brakePower)/3600-k.friction)<1e-7)
        if isfield(L,'mec_veh_FiGradeRes_info')
            gradeWork=trapz(L.sec,L.mec_veh_FiGradeRes_info.*L.mec_veh_transVel)/3.6e6;
            assert(abs(gradeWork-k.climb)<1e-7)
        end
    end
    assert(abs(energy-k.net)<1e-7 && abs(distance-k.km*1000)<1e-6)
    assert(abs(k.draw-k.returned-k.net)<1e-7 && abs(k.climbing-k.descending-k.climb)<1e-7)
    assert(abs(sum(runs{i}.bins.mode.values(:,3))-energy)<1e-7)
    assert(k.balancePct<cfg.balanceTolerancePct && k.aliasError<1e-7 && k.dcResidual<cfg.powerResidualKW)
    assert(k.gearSpeedError<1e-6 && k.gearResidual<cfg.powerResidualKW)
    gs=runs{i}.gearSummary;
    assert(abs(sum(gs.byGear(:,5))-k.gearLoss)<1e-7)
    assert(abs(k.gearTractionLoss+k.gearRegenLoss-k.gearLoss)<1e-7)
    if gs.mapped
        assert(k.gearMapError<1e-7 && k.gearPeakLoss>=0)
        assert(abs(sum(runs{i}.maps{10}.energy,'all')-k.gearLoss)<1e-7)
        assert(max(abs(L.hvs_zfCetrax_gbxIn_power_kW-L.hvs_zfCetrax_gbxOut_power_kW-L.hvs_zfCetrax_gbx_pwrLoss_info))<1e-7)
    end
    if isfield(L,'hvs_zfCetrax_gbxOut_rotSpeed')
        speed=L.hvs_zfCetrax_gbxOut_rotSpeed;
    else
        speed=L.hvs_zfCetrax_gbxOut_rotspeed;
    end
    assert(abs(k.gearPeak-max(speed))<1e-8)
    if isfile(fullfile(model,'EV_Bus_2027_Model_Info.xlsx'))
        raw=runs{i}.native;
        if isfield(L,'eess_BatHW_P_SysPwr')
            rows=runs{i}.signalRows;
            unit=rows{strcmp(rows(:,3),'logout.eess_BatHW_P_SysPwr'),4};
            assert(ismember(string(unit),["W","kW"]))
            scale=1+999*strcmp(unit,'kW');
            assert(max(abs(L.eess_BatHW_P_SysPwr(:)*scale+power))<1e-6)
        end
        [found,ix]=ismember(runs{i}.trace.time,round(L.sec(:),6));
        assert(all(found) && max(abs(raw.hvs_zfCetrax_gbxOut_rotSpeed-speed(ix)))<1e-7)
        assert(max(abs(raw.Excel_drv_AccPdl_pos-100*L.drv_AccPdl_pos(ix)))<1e-7)
        assert(max(abs(raw.Excel_BrkPdlPosn_Cval-100*L.BrkPdlPosn_Cval(ix)))<1e-7)
        assert(max(abs(raw.Excel_ENM_RecupPwrLim_Cval+L.ENM_RecupPwrLim_Cval(ix)))<1e-7)
        if isfield(L,'pne_brk_Axle1_BrakingPower') && isfield(L,'mec_veh_transVel')
            assert(max(abs(raw.Excel_pne_brk_Axle1_BrakingPower-brakePower(ix)))<1e-7)
            assert(max(abs(raw.Excel_pne_brk_Axle1_left_torque.*L.mec_veh_transVel(ix)/1000-brakePower(ix)))<1e-6)
        end
        if isfield(L,'hvs_zfCetrax_gbx_pwrLoss_info')
            assert(max(abs(raw.hvs_zfCetrax_gbx_pwrLoss_info-L.hvs_zfCetrax_gbx_pwrLoss_info(ix)))<1e-7)
        elseif isfield(L,'hvs_zfCetrax_gbx_PwrLoss_info')
            assert(max(abs(raw.hvs_zfCetrax_gbx_pwrLoss_info-L.hvs_zfCetrax_gbx_PwrLoss_info(ix)))<1e-7)
        end
        if isfield(L,'hvs_EMD1_ACT_DcLinkPower')
            assert(max(abs(raw.eess_BatHW_P_SysLossPwr/1000-raw.eess_wasteHeat_power))<1e-7)
            assert(max(abs(raw.hvs_EMD1_ACT_Motorspeed*pi/30-raw.hvs_zfCetrax_em1_rotSpeed))<1e-7)
        end
    end
    fprintf('%s   %.3f km   %.4f kWh   %.5f%% residual\n',runs{i}.file,k.km,k.net,k.balancePct)
end
fprintf('Passed integration, event, input, alias and HTML checks for %d runs.\n',numel(inputs))
end

function expectError(fn,fragment)
try
    fn();
catch err
    assert(contains(err.message,fragment),'Unexpected failure %s',err.message)
    return
end
error('Expected failure containing %s',fragment)
end

function removeTest(file,out)
delete(file)
rmdir(out)
end
