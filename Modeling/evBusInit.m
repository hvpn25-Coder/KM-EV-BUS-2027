function sMP = evBusInit(data,routeName,routeMode,enableCruise)
% Use workbook defaults unless a validated GUI snapshot is supplied.
modelDir = fileparts(mfilename('fullpath'));
if nargin==0 || isempty(data)
    file = fullfile(modelDir,'EV_Bus_2027_Model_Info.xlsx');
    fields = readcell(file,'Sheet','sMP Parameters','Range','C6:E500');
    other = readcell(file,'Sheet','Other Parameters','Range','C6:E500');
    data = [fields; other];
    evBusParameterUnits(data)
end
named=cellfun(@ischar,data(:,1));
data(named,1)=regexprep(data(named,1),'\s*,\s*',',');
keys = {'sMP.phys.hvs.cableResistance_Ohm','sMP.global.mec_massVehicle_kg','sMP.global.mec_rWheelDriven*0.001','sMP.phys.mec.mec_fRollCoeffOverall','sMP.phys.mec.aero.aeroCdA_m2','rho','g','rollV','kp','ki','iMax','brake','sMP.global.mec_iDiffAxle','shift1','shift2','loadOn','loadOff','loadTau','shiftHys','shiftRPM','driveKW','regenKW','sMP.phys.eess.HVBA_n','sMP.phys.eess.bat_soh','sMP.ctrl.bms.BMS_EOL_LimCellCpAh,sMP.phys.eess.cell_capacity','sMP.phys.eess.SOC_init','sMP.phys.eess.Temp_init','heatCap','cool','auxKW','brcPwrLim','dt','logDt'};
sMP = evBusMetadata(data);
ratios = readLiteral(data,'sMP.ctrl.cpc.dep.iT');
assert(isequal(size(ratios),[1 3]) && all(ratios>0) && ratios(1)<=10 && all(diff(ratios)<0), ...
    'Enter three descending positive ratios as a row in sMP.ctrl.cpc.dep.iT.')
sMP.ctrl.cpc.dep.iT = ratios;
for j = 1:numel(keys)
    name = keys{j};
    row = find(strcmp(data(:,1),name));
    assert(isscalar(row),'Missing or duplicate Parameter key %s',name)
    x = data{row,2};
    validateattributes(x,{'numeric'},{'scalar','finite','real'},'Parameter',name)
    if ~ismember(name,{'sMP.phys.hvs.cableResistance_Ohm','sMP.phys.eess.Temp_init','sMP.phys.eess.SOC_init','sMP.phys.mec.mec_fRollCoeffOverall','sMP.phys.mec.aero.aeroCdA_m2','ki','cool','auxKW','brcPwrLim','regenKW'})
        assert(x>0,'%s must be positive.',name)
    elseif ~strcmp(name,'sMP.phys.eess.Temp_init')
        assert(x>=0,'%s must be nonnegative.',name)
    end
    switch name
        case 'sMP.ctrl.bms.BMS_EOL_LimCellCpAh,sMP.phys.eess.cell_capacity'
            sMP.ctrl.bms.BMS_EOL_LimCellCpAh = x;
            sMP.phys.eess.cell_capacity = x;
        case 'sMP.phys.hvs.cableResistance_Ohm'
            sMP.phys.hvs.cableResistance_Ohm = x;
        case {'sMP.phys.eess.HVBA_n','sMP.phys.eess.SOC_init', ...
              'sMP.phys.eess.Temp_init','sMP.phys.eess.bat_soh'}
            sMP.phys.eess.(extractAfter(name,'sMP.phys.eess.')) = x;
        case 'sMP.phys.mec.mec_fRollCoeffOverall'
            sMP.phys.mec.mec_fRollCoeffOverall = x;
        case 'sMP.phys.mec.aero.aeroCdA_m2'
            % Cd times frontal area in m^2. The model applies rho/2.
            sMP.phys.mec.aero.aeroCdA_m2 = x;
        case 'sMP.global.mec_massVehicle_kg'
            sMP.global.mec_massVehicle_kg = x;
        case 'sMP.global.mec_rWheelDriven*0.001'
            % The sheet gives metres. The underlying field stores mm.
            sMP.global.mec_rWheelDriven = x*1000;
        case 'sMP.global.mec_iDiffAxle'
            sMP.global.mec_iDiffAxle = x;
        otherwise
            sMP.(name) = x;
    end
end
assert(sMP.logDt>=sMP.dt && abs(sMP.logDt/sMP.dt-round(sMP.logDt/sMP.dt))<1e-9,'Logging interval must be a whole multiple of dt.')
% Each table has its own column vectors and temperature-by-SOC matrix.
for mode = {'Charge','Discharge'}
    suffix = 'Cha';
    if strcmp(mode{1},'Discharge'), suffix = 'Dch'; end
    names = {['ocv' mode{1}],['tempOcv' suffix 'Tab'],['socOcv' suffix 'Tab']};
    [V,T,Q] = readBatteryCells(data,names);
    sMP.phys.eess.(names{1}) = V;
    sMP.phys.eess.(names{2}) = T;
    sMP.phys.eess.(names{3}) = Q;
end
[sMP.phys.eess.resChaTab,sMP.phys.eess.tempReChaTab,sMP.phys.eess.socReChaTab] = ...
    readBatteryCells(data,{'resChaTab','tempReChaTab','socReChaTab'});
[sMP.phys.eess.resDchTab,sMP.phys.eess.tempReDchTab,sMP.phys.eess.socReDchTab] = ...
    readBatteryCells(data,{'resDchTab','tempReDchTab','socReDchTab'});
for mode = {'ChargeLimit','DischargeLimit'}
    prefix = mode{1};
    map = readBmsMap(data,['sMP.ctrl.bms.' prefix]);
    sMP.ctrl.bms.([prefix '_Current']) = map.values;
    sMP.ctrl.bms.([prefix '_Temp']) = map.tempC;
    sMP.ctrl.bms.([prefix '_Soc']) = map.socPct;
end
battery = sMP.phys.eess;
assert(battery.HVBA_n==fix(battery.HVBA_n),'HVBA_n must be a positive integer.')
assert(battery.SOC_init<=100,'SOC_init must be between 0 and 100 percent.')
assert(battery.bat_soh<=100,'bat_soh must be positive and at most 100 percent.')
assert(sMP.dt<=0.05,'Check dt.')
[drive,sMP.lossReserveW] = readDriveMaps(data);
sMP.phys.hvs.drvEmot = drive;
% Reserve cable heat at peak drive power and the lowest mapped bus voltage.
peakA=(2000*sMP.driveKW+sMP.lossReserveW)/drive.emot_vltTab_3rdD(1);
sMP.lossReserveW=sMP.lossReserveW+peakA^2*sMP.phys.hvs.cableResistance_Ohm;
% Combined input shaft, signed torque, common motor rpm and discrete gear.
gb.inputTorque_Nm=readVector(data,'sMP.phys.hvs.gbx.inputTorque_Nm');
gb.gearNumber=readVector(data,'sMP.phys.hvs.gbx.gearNumber');
gb.powerLoss_kW=readLiteral(data,'sMP.phys.hvs.gbx.powerLoss_kW');
tq=gb.inputTorque_Nm;rpm=drive.emot_nTab_1stD;
assert(isequal(gb.gearNumber,(1:numel(ratios))'),'Gearbox map pages must be gears 1, 2 and 3 in order.')
assert(all(diff(tq)>0)&&any(tq==0)&&tq(1)<=2*min(drive.emot_trqMinRow)&&tq(end)>=2*max(drive.emot_trqMaxRow), ...
    'Gearbox torque must increase, include zero and cover both motors combined.')
assert(isequal(size(gb.powerLoss_kW),[numel(rpm),numel(tq),numel(ratios)]), ...
    'Gearbox loss dimensions must match input rpm, signed torque and gear.')
assert(all(gb.powerLoss_kW>=0,'all')&&all(gb.powerLoss_kW(1,:,:)==0,'all')&&all(gb.powerLoss_kW(:,tq==0,:)==0,'all'), ...
    'Gearbox losses must be nonnegative and zero at rest or zero torque.')
% A monotone torque transfer also makes the adjacent gear calculation invertible.
shaftKW=rpm*tq'*pi/30000;
assert(all(diff(shaftKW(2:end,:)-gb.powerLoss_kW(2:end,:,:),1,2)>0,'all'), ...
    'Gearbox output power must increase with signed input torque at every nonzero speed.')
gb.brakeFactor=1+max(gb.powerLoss_kW(2:end,tq<0,:)./abs(shaftKW(2:end,tq<0)),[],'all');
sMP.phys.hvs.gbx=gb;
% Final drive loss is specified at the wheel side for forward motion.
u = readLiteral(data,'sMP.phys.mec.axle2.axleLoss_y_torqueAxleIn_Nm');
n = readLiteral(data,'sMP.phys.mec.axle2.axleLoss_x_speedAxleOut_rpm');
loss = readLiteral(data,'sMP.phys.mec.axle2.axleLoss_map_torqueAxleIn_Nm');
assert(iscolumn(u) && all(diff(u)>0) && u(1)<0 && u(end)>0 && any(u==0),'Axle input torque must be an ascending signed column including zero.')
assert(isrow(n) && numel(n)>=2 && n(1)==0 && all(diff(n)>0),'Axle output RPM must be an ascending row starting at zero.')
assert(isequal(size(loss),[numel(u),numel(n)]) && all(loss>=0,'all') && all(loss(u==0,:)==0),'Check axle loss dimensions, sign and zero-load row.')
ratio = sMP.global.mec_iDiffAxle;
assert(all(loss(u>0,:)<ratio*u(u>0),'all'),'Axle loss exceeds available driving torque.')
axle = struct('axleLoss_y_torqueAxleIn_Nm',u,'axleLoss_x_speedAxleOut_rpm',n,'axleLoss_map_torqueAxleIn_Nm',loss);
% Bound braking torque at each speed. Friction fills any remaining demand.
axle.brakeFactor = gb.brakeFactor*(1 + max(loss(u<0,:)./(-ratio*u(u<0)),[],1));
sMP.phys.mec.axle2 = axle;
% Peak torque remains the pedal and gear-load calibration reference.
sMP.torque = max(drive.emot_trqMaxRow);
assert(sMP.shiftRPM<=drive.emot_nTab_1stD(end),'Shift guard exceeds the motor speed range.')
assert(sMP.shift2>sMP.shift1,'Check gear ratios and shift speeds.')
assert(sMP.loadOff<sMP.loadOn && sMP.loadOn<1,'Require 0 < loadOff < loadOn < 1.')
assert(sMP.shiftHys<min(sMP.shift1,sMP.shift2-sMP.shift1),'Speed hysteresis exceeds the gear spacing.')
% Speeds above which a load request cannot hold the lower gear.
rpmToKmh = (pi/30)*3.6*(sMP.global.mec_rWheelDriven*0.001)/sMP.global.mec_iDiffAxle;
sMP.hold1 = min(sMP.shift2-sMP.shiftHys,sMP.shiftRPM*rpmToKmh/ratios(1));
sMP.hold2 = sMP.shiftRPM*rpmToKmh/ratios(2);
assert(sMP.hold1>sMP.shift1 && sMP.hold2>sMP.shift2,'Check lower gear RPM guard and shift speeds.')
% Route is independent of the vehicle workbook.
if nargin<2, routeName='Stuttgart_Hamburg.mat'; end
routeName = char(routeName);
assert(ismember(string(routeName),string({dir(fullfile(modelDir,'Route','*.mat')).name})), ...
    'Select an existing MAT file in Modeling/Route.')
routeFile = fullfile(modelDir,'Route',routeName);
sMP.routeFile = routeName;
[sMP.bdry.env,sMP.route] = evBusRoute(routeFile);
if nargin<3,routeMode='time';end
sMP.routeMode=validatestring(routeMode,{'time','distance'});
sMP.distanceMode=double(strcmp(sMP.routeMode,'distance'));
road=sMP.bdry.env.road;
% Keep the route eligibility mask intact. Both PI loops track the selected
% reference continuously so their integral states match at handover.
% Flat lookups keep the binary flag and the cruise entry speed constant.
idx=(1:numel(road.m_Way))';
cc.axis=road.m_Way;
if ~sMP.distanceMode
    idx=sMP.bdry.env.stationIndex;
    cc.axis=sMP.route(:,1);
end
if nargin<4,enableCruise=false;end
validateattributes(enableCruise,{'logical','numeric'},{'scalar','binary'})
sMP.ctrl.cpc.cruiseEnabled=logical(enableCruise);
cc.flag=road.sta_CCFlag(idx).*sMP.ctrl.cpc.cruiseEnabled;
entry=find(diff([0;cc.flag])==1);
start=zeros(size(idx));start(entry)=entry;
cc.setKmh=3.6*road.mps_SpeedRq(idx(max(1,cummax(start)))).*cc.flag;
sMP.bdry.env.cruise=cc;
first=[true;diff(sMP.bdry.env.stationIndex)>0];
sMP.bdry.env.ambient_C=sMP.route(first,4);
% Each zero-speed station is visited once. The end always terminates the run.
points=find(road.mps_SpeedRq==0 | road.s_StopTime>0);
if road.s_StopTime(1)==0,points(points==1)=[];end
points=unique([points;numel(road.m_Way)]);
stops.count=numel(points);
% Simulink lookup tables require two breakpoints even on a non-stop trip.
if stops.count==1,points=[points;points];end
stops.index=(1:numel(points))';
stops.position=road.m_Way(points);
stops.duration=road.s_StopTime(points);
stops.ticks=ceil(stops.duration/sMP.dt-1e-9);
stops.tolerance=0.04; % m before the station to request the final brake
stops.launch=0.35; % m/s to leave a stationary waypoint
sMP.bdry.env.stops=stops;
t = sMP.route(:,1);
% Apply the final brake two solver steps before each scheduled dwell.
% Keep the brake applied through a terminal stop, including the last sample.
arrival=find(diff(sMP.bdry.env.stationIndex)==0);
holdOn=max(t(arrival)-2*sMP.dt,0);
holdOff=t(arrival+1);
edges=[holdOn;holdOff(holdOff<t(end))];
change=[ones(size(holdOn));-ones(nnz(holdOff<t(end)),1)];
[times,~,bin]=unique([0;edges;t(end)]);
active=cumsum(accumarray(bin,[0;change;0]))>0;
sMP.bdry.env.timedHold=[times double(active)];
sMP.simStopTime=t(end);
if sMP.distanceMode
    % A stalled or depleted vehicle must not run indefinitely.
    sMP.simStopTime=ceil((2*t(end)+300)/sMP.dt)*sMP.dt;
end
assert(numel(t)>=2 && t(1)==0 && all(diff(t)>0) && all(sMP.route(:,2)>=0),'Route time must increase from zero and speed must be nonnegative.')
assert(abs(t(end)/sMP.dt-round(t(end)/sMP.dt))<1e-6,'End time must be a multiple of dt.')
end

function A = readLiteral(data,key)
% Read numeric matrix literals without executing workbook text.
    idx = find(strcmp(data(:,1),key));
    assert(isscalar(idx),'Missing or duplicate Parameter key %s.',key)
    A = evBusNumeric(data{idx,2},key);
end

function v = readVector(data,key)
v = readLiteral(data,key);
assert(isvector(v) && numel(v)>=2,'%s must be a vector with at least two values.',key)
v = v(:);
end

function [V,T,Q] = readBatteryCells(data,names)
V = readLiteral(data,['sMP.phys.eess.' names{1}]);
T = readVector(data,['sMP.phys.eess.' names{2}]);
Q = readVector(data,['sMP.phys.eess.' names{3}]);
assert(numel(T)>=2 && numel(Q)>=2 && all(diff(T)>0) && all(diff(Q)>0) && Q(1)>=0 && Q(end)<=100,'Check %s temperature and SOC breakpoints.',names{1})
assert(isequal(size(V),[numel(T),numel(Q)]) && all(V>0,'all'),'%s must contain a positive value for every temperature and SOC pair.',names{1})
end

function [d,reserveW] = readDriveMaps(data)
d.emot_nTab_1stD = readVector(data,'sMP.phys.hvs.drvEmot.emot_nTab_1stD');
d.emot_trqMaxRow = readVector(data,'sMP.phys.hvs.drvEmot.emot_trqMaxRow');
d.emot_trqMinRow = readVector(data,'sMP.phys.hvs.drvEmot.emot_trqMinRow');
assert(isequal(size(d.emot_nTab_1stD),size(d.emot_trqMaxRow),size(d.emot_trqMinRow)),'Each torque curve must have one entry per speed.')
assert(d.emot_nTab_1stD(1)==0 && all(diff(d.emot_nTab_1stD)>0),'Motor rpm must increase from zero.')
assert(all(d.emot_trqMaxRow>=0 & d.emot_trqMinRow<=0) && max(d.emot_trqMaxRow)>0 && d.emot_trqMinRow(1)==0 && d.emot_trqMaxRow(end)==0 && d.emot_trqMinRow(end)==0,'Check signed torque limits and endpoints.')
d.emot_trqTab_2nd = readVector(data,'sMP.phys.hvs.drvEmot.emot_trqTab_2nd');
d.emot_vltTab_3rdD = readVector(data,'sMP.phys.hvs.drvEmot.emot_vltTab_3rdD');
r = d.emot_nTab_1stD;
t = d.emot_trqTab_2nd;
v = d.emot_vltTab_3rdD;
assert(all(diff(t)>0) && any(t==0) && t(1)<=min(d.emot_trqMinRow) && t(end)>=max(d.emot_trqMaxRow),'Check signed loss torque axis.')
assert(v(1)>0 && all(diff(v)>0),'DC voltage breakpoints must be positive and increasing.')
for name = {'emot_mot_pwrLoss','emot_inv_pwrLoss'}
    A = readLiteral(data,['sMP.phys.hvs.drvEmot.' name{1}]);
    assert(isequal(size(A),[numel(r),numel(t),numel(v)]),'Check speed, torque and voltage dimensions in %s.',name{1})
    assert(all(A>=0,'all') && all(A(:,t==0,:)==0,'all'),'Use nonnegative losses and zero at zero torque in %s.',name{1})
    d.(name{1}) = A;
end
% Trilinear interpolation cannot exceed the largest combined vertex.
loss = d.emot_mot_pwrLoss + d.emot_inv_pwrLoss;
reserveW = 2*max(loss(:,t>=0,:),[],'all');
end

function map = readBmsMap(data,sheet)
map.tempC = readVector(data,[sheet '_Temp']);
map.socPct = readVector(data,[sheet '_Soc']);
map.values = readLiteral(data,[sheet '_Current']);
assert(isequal(size(map.values),[numel(map.tempC),numel(map.socPct)]),'Check temperature rows and SOC columns in %s.',sheet)
assert(all(isfinite(map.tempC)) && all(diff(map.tempC)>0),'Check increasing temperatures in %s.',sheet)
assert(all(isfinite(map.socPct)) && all(diff(map.socPct)>0) && map.socPct(1)>=0 && map.socPct(end)<=100,'Check increasing SOC percentages in %s.',sheet)
assert(all(isfinite(map.values),'all'),'Missing or invalid data in %s.',sheet)
assert(map.socPct(1)==0 && map.socPct(end)==100,'Cover 0 to 100 percent SOC in %s.',sheet)
if strcmp(sheet,'sMP.ctrl.bms.ChargeLimit')
    assert(all(map.values>=0,'all') && all(map.values(:,end)==0),'Use nonnegative charging limits and zero at full SOC.')
else
    assert(all(map.values<=0,'all') && all(map.values(:,1)==0),'Use nonpositive discharge limits and zero at empty SOC.')
end
end
