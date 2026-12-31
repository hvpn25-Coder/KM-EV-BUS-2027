function [R,ix]=evDetail(R,S,P,c,K)
t=S.time; dt=diff(t); n=numel(t);km=S.km;
E=@(x)trapz(t,x)/3600;
duration=@(x)trapz(t,double(x));
a=P.phys.mec.axle2;d=P.phys.hvs.drvEmot;b=P.phys.eess;bm=P.ctrl.bms;
ratio=P.global.mec_iDiffAxle;r=P.global.mec_rWheelDriven*.001;m=P.global.mec_massVehicle_kg;
f=P.phys.mec.mec_fRollCoeffOverall;drag=P.phys.mec.aero.aeroCdA_m2*P.rho/2;
% Operating bins use initial state and trapezoidal interval totals.
mode=ones(n,1);mode(S.accel>.05)=2;mode(S.accel<-.05)=3;
mode(abs(S.wheel)<.5)=4;mode(S.regen>.1)=5;mode(S.friction>.1)=6;mode(S.speed<c.stopSpeedKmh)=7;
R.bins.mode=group(mode,{'Steady','Accelerating','Decelerating','Coasting','Regen only','Service / blended','Stopped'});
R.bins.gear=group(S.gear,{'First','Second','Third'});
R.bins.speed=band(S.speed,[.5 10 20 30 40 50 60 70 80 90]);
R.bins.grade=band(S.grade,[-6 -3 -1 1 3 6]);
R.bins.acceleration=band(S.accel,[-1 -.5 -.1 .1 .5 1]);
R.bins.ambient=band(S.ambient,[-10 0 10 20 30]);
R.bins.SOC=band(S.soc,10:10:90);
seg=floor(km/c.segmentKm)+1;
R.segments=group(seg,cellstr(compose('%.2f',(0:max(seg)-1)*c.segmentKm)));
% Treat engine-side equal-share motor limits and voltage-dependent losses together.
S.alternative=zeros(n,1);S.bestGear=S.gear;
rpmAxis=d.emot_nTab_1stD; torqueAxis=d.emot_trqTab_2nd;voltAxis=d.emot_vltTab_3rdD;
V=clip(S.voltage,voltAxis);
R.envelope=[]; test=(1:120)';speed=test/3.6;out=speed*30/(pi*r);
for j=1:numel(P.ctrl.cpc.dep.iT)
    g=P.ctrl.cpc.dep.iT(j);
    rpm=S.outRPM*ratio*g; tq=S.gearbox/(2*g);
    % Solve for equal output torque using the candidate gear's own loss page.
    altLoss=zeros(n,1);
    if isfield(P.phys.hvs,'gbx')
        gb=P.phys.hvs.gbx;
        use=find(abs(S.gear-j)==1 & rpm<=rpmAxis(end) & rpm>0 & tq~=0);
        rr=rpm(use);omega=max(rr*pi/30,1e-6);
        target=2*tq(use);
        lookup=griddedInterpolant({rpmAxis,gb.inputTorque_Nm},gb.powerLoss_kW(:,:,j),'linear','nearest');
        lo=ones(size(rr))*gb.inputTorque_Nm(1);hi=ones(size(rr))*gb.inputTorque_Nm(end);
        for iter=1:32
            mid=(lo+hi)/2;
            below=mid-1000*lookup(rr,mid)./omega<target;
            lo(below)=mid(below);hi(~below)=mid(~below);
        end
        mid=(lo+hi)/2;altLoss(use)=lookup(rr,mid);
        tq(use)=mid/2;
        tq(use(abs(mid-1000*altLoss(use)./omega-target)>1e-5))=NaN;
    end
    cap=min(interp1(rpmAxis,d.emot_trqMaxRow,clip(rpm,rpmAxis)),P.driveKW*30000./max(pi*rpm,eps));
    low=max(interp1(rpmAxis,d.emot_trqMinRow,clip(rpm,rpmAxis)),-P.regenKW*30000./max(pi*rpm,eps));
    ok=abs(S.gear-j)==1 & rpm<=rpmAxis(end) & tq>=low & tq<=cap & (rpm<=P.shiftRPM | j==3) & S.voltage==V;
    if any(ok)
        mot=interpn(rpmAxis,torqueAxis,voltAxis,d.emot_mot_pwrLoss,rpm(ok),tq(ok),V(ok));
        inv=interpn(rpmAxis,torqueAxis,voltAxis,d.emot_inv_pwrLoss,rpm(ok),tq(ok),V(ok));
        loss=(mot+inv)/500;
        dc=S.gearPower(ok)+altLoss(ok)+loss+S.aux(ok);
        delta=S.motor(ok)+S.inverter(ok)+S.gearLoss(ok)-loss-altLoss(ok);
        ix=find(ok);better=dc<=S.driveKW(ok)&dc>=-S.chargeKW(ok)&delta>S.alternative(ok);
        S.alternative(ix(better))=delta(better);S.bestGear(ix(better))=j;
    end
    rot=out*ratio*g;
    input=2*g*min(interp1(rpmAxis,d.emot_trqMaxRow,rot,'linear',0),P.driveKW*30000./(pi*rot));
    input(rot>P.shiftRPM & j<3)=0;
    input=input-g*1000*evGearLoss(P,rot,input/g,j*ones(size(rot)))./(rot*pi/30);
    loss=interp2(a.axleLoss_x_speedAxleOut_rpm,a.axleLoss_y_torqueAxleIn_Nm,a.axleLoss_map_torqueAxleIn_Nm, ...
        clip(out,a.axleLoss_x_speedAxleOut_rpm),clip(input,a.axleLoss_y_torqueAxleIn_Nm));
    R.envelope(:,j)=(input*ratio-loss)/r;
end
road=m*P.g*f+drag*speed.^2;
margin=max(R.envelope,[],2)-road;
K.topEstimate=max([0;test(margin>=0)]);
R.envelope=[test R.envelope road margin/m 100*margin/(m*P.g)];
K.alternative=E(S.alternative);
K.zeroSpeedForce=max(R.envelope(1,2:4));
intervals=[0 20;0 30;0 50;0 60;0 80;30 60;60 80];
for j=1:size(intervals,1)
    start=intervals(j,1);finish=intervals(j,2);speedStart=max(.5,start);
    ix=find(S.speed(1:end-1)<=speedStart & S.speed(2:end)>speedStart);
    times=[];
    for idx=ix(:)'
        endAt=find(S.speed(idx+1:end)>=finish | S.speed(idx+1:end)<=speedStart,1);
        if ~isempty(endAt) && S.speed(idx+endAt)>=finish && min(S.accel(idx:idx+endAt-1))>-.2
            times(end+1)=t(idx+endAt)-t(idx); %#ok<AGROW>
        end
    end
    R.acceleration(j,:)=[start finish numel(times) min([NaN times],[],'omitnan')];
end
% Point density uses nearest calibration node and sample residence time.
weights=[dt;0]/2+[0;dt]/2;
maps={};
addMap('Motor loss','W',torqueAxis,rpmAxis,d.emot_mot_pwrLoss,S.torque/2,S.rpm,'Torque (Nm)','Speed (rpm)',S.motor)
addMap('Inverter loss','W',torqueAxis,rpmAxis,d.emot_inv_pwrLoss,S.torque/2,S.rpm,'Torque (Nm)','Speed (rpm)',S.inverter)
addMap('Axle loss','Nm',a.axleLoss_x_speedAxleOut_rpm,a.axleLoss_y_torqueAxleIn_Nm,a.axleLoss_map_torqueAxleIn_Nm,S.outRPM,S.gearbox,'Output rpm','Input Nm',S.axle)
for side={'Charge','Discharge'}
    label=side{1};code='Cha';if strcmp(label,'Discharge'),code='Dch';end
    addMap([label ' OCV'],'V',b.(['socOcv' code 'Tab']),b.(['tempOcv' code 'Tab']),b.(['ocv' label]),S.soc,S.temp,'SOC (%)','Temperature (°C)',S.heat)
    addMap([label ' resistance'],'ohm',b.(['socRe' code 'Tab']),b.(['tempRe' code 'Tab']),b.(['res' code 'Tab']),S.soc,S.temp,'SOC (%)','Temperature (°C)',S.heat)
    addMap([label ' limit'],'A',bm.([label 'Limit_Soc']),bm.([label 'Limit_Temp']),bm.([label 'Limit_Current']),S.soc,S.temp,'SOC (%)','Temperature (°C)',abs(S.battery))
end
if isfield(P.phys.hvs,'gbx')
    gb=P.phys.hvs.gbx;
    addMap('Gearbox loss','kW',gb.inputTorque_Nm,rpmAxis,gb.powerLoss_kW,S.torque,S.rpm, ...
        'Combined input torque (Nm)','Input speed (rpm)',S.gearLoss)
end
R.maps=maps;
K.clipped=sum(cellfun(@(x)x.clipped,maps));
% Identify the immediate torque constraint at every sample.
high=S.request>S.upper+1e-4; low=S.request<S.lower-1e-4;
motHi=high & S.upper>=S.motorMax-1e-4;
motLo=low & S.lower<=S.motorMin+1e-4;
pHi=motHi & abs(S.shaft-2*P.driveKW)<.05;pLo=motLo & abs(S.shaft+2*P.regenKW)<.05;
K.tracClip=duration(high);K.recClip=duration(low);K.powerClip=duration(pHi|pLo);
K.electricClip=duration((high&~motHi)|(low&~motLo));
K.deficitClip=duration(high & S.error>c.speedTolerance);
K.deficitTime=duration(S.error>c.speedTolerance);
% Remaining wheel braking with both torque and charging headroom.
extraNm=max(0,S.torque-S.lower); head=max(0,S.chargeKW+S.battery);
extra=min([S.friction extraNm.*S.rpm*pi/30000 head],[],2);
K.brakeScreen=E(max(extra,0));
K.frictionAtLimit=E(S.friction.*low);
K.standstillForce=max(abs(S.forceError(S.speed<=c.stopSpeedKmh)),[],'omitnan');
if isempty(K.standstillForce),K.standstillForce=0;end
shift=find(diff(S.gear)~=0)+1;
hunt=false(n,1);R.shifts=zeros(numel(shift),10);
for j=1:numel(shift)
    z=shift(j);u=z-1;
    hunt(z)=j>1 && t(z)-t(shift(j-1))<=c.gearHuntSeconds && S.gear(z)==S.gear(shift(j-1)-1);
    R.shifts(j,:)=[t(z) km(z) S.gear(u) S.gear(z) S.speed(z) S.rpm(u) S.rpm(z) S.torque(u) S.torque(z) S.reserve(z)];
end
K.hunts=nnz(hunt);
K.peakDecelKW=max(S.braking);K.brakeMismatch=max(abs(S.serviceN+max(-S.wheelN,0)-S.brakeDemand*P.brake/100));
K.peakDriveLimit=max(S.driveKW);K.peakChargeLimit=max(S.chargeKW);
K.maxThermalRate=max(gradient(S.temp,t)*60);
events={};counts={}; spikes=abs(S.dcError)+abs(S.axleError)+abs(S.driveError)+abs(S.shaft-S.gearLoss-S.gearPower);
detect('Speed miss',abs(S.error)>c.speedTolerance,abs(S.error),'km/h',c.minEventSeconds)
detect('Drive clipping',high,S.request-S.upper,'Nm',c.minEventSeconds)
detect('Regen clipping',low,S.lower-S.request,'Nm',c.minEventSeconds)
detect('BMS proximity',S.util>=100*c.nearLimit,S.util,'%',c.minEventSeconds)
detect('Friction braking',S.friction>c.minimumPowerKW,S.friction,'kW',c.minEventSeconds)
detect('Shift reversal',hunt,ones(n,1),'shift',0)
detect('Downshift', [false;diff(S.gear)<0],abs(S.torque),'Nm',0)
detect('Power imbalance',spikes>c.powerResidualKW,spikes,'kW',0)
detect('Temperature rise',gradient(S.temp,t)*60>c.temperatureRate,gradient(S.temp,t)*60,'°C/min',c.minEventSeconds)
for key={'motor','inverter','axle','heat','battery'}
    q=S.(key{1});sorted=sort(q);lim=sorted(ceil(n*c.lossPercentile/100));
    detect(['High ' key{1}],q>=lim & q>0,q,'kW',c.minEventSeconds)
end
R.events=events;R.counts=counts;
R.lag=NaN;
if std(S.target)>0
    % Find best integer delay on a common interior interval.
    lagMax=min(round(3/K.step),floor(n/4)); testLag=0:lagMax;
    misfit=arrayfun(@(lag)mean((S.target(1:n-lagMax)-S.speed(1+lag:n-lagMax+lag)).^2),testLag);
    [~,opt]=min(misfit);R.lag=(opt-1)*K.step;
end
% Fixed-cycle sensitivity. Separate storage and terminal boundaries.
R.sensitivity={};
for fraction=c.reductionsPct(:)'/100
    screen('Vehicle mass',fraction,fraction*(K.rolling+K.climb+K.kinetic),'Wheel work')
    screen('Drag area',fraction,fraction*K.drag,'Wheel work')
    screen('Rolling coefficient',fraction,fraction*K.rolling,'Wheel work')
end
for cut=c.auxCutsKW(:)'
    screen(sprintf('Auxiliary -%g kW',cut),0,E(min(S.aux,cut)),'DC demand')
end
for key={'motor','inverter','axle','heat'}
    fcut=c.lossCutPct/100;
    screen(key{1},fcut,K.(key{1})*fcut,'Loss only')
end
screen('Gearbox',c.lossCutPct/100,K.gearLoss*c.lossCutPct/100,'Loss only')
screen('Gear selection',0,K.alternative,'Ideal adjacent gear')
K.driveOnlyClip=duration(motHi&~pHi);K.shaftPowerClip=duration(pHi);
K.genOnlyClip=duration(motLo&~pLo);K.genPowerClip=duration(pLo);
K.lowSpeedBrake=E(S.friction.*(S.speed<5));
K.meanPackTemp=duration(S.temp)/K.duration;
K.maxGradeForce=max(S.gradeN);K.peakWheel=max(S.wheelN);
K.motorHot=E(S.motor.*(S.rpm>=P.shiftRPM));K.meanResistance=duration(S.resistance)/K.duration;
K.constantPower=duration(abs(S.shaft-2*P.driveKW)<.05);
K.constantTorque=duration(abs(S.torque-2*max(d.emot_trqMaxRow))<.05);
K.chgPeakUtil=100*max([0;S.current./max(S.charge,eps)]);
K.disPeakUtil=100*max([0;-S.current./max(-S.discharge,eps)]);
K.auxRegen=K.auxRecovered;
K.gradeUpTime=duration(S.grade>1);K.gradeDownTime=duration(S.grade< -1);
K.routeAscentP=K.up-K.down;
K.auxOpen=K.aux*100/K.km;
K.rollingWh=K.rolling*1000/K.km;
K.airWh=K.drag*1000/K.km;
if isfield(S,'stopRequest')
    road=P.bdry.env.road;
    x=min(S.km*1000,road.m_Way(end));
    reference=sqrt(interp1(road.m_Way,road.mps_SpeedRq.^2,x));
    reference=max(reference,P.bdry.env.stops.launch);
    reference(logical(S.stopRequest))=0;
    reference=3.6*reference;
else
    reference=interp1(P.route(:,1),P.route(:,2),t,'linear','extrap');
end
if isfield(S,'cruise')
    cc=P.bdry.env.cruise;
    axisValue=t;
    if P.distanceMode,axisValue=min(S.km*1000,cc.axis(end));end
    setpoint=interp1(cc.axis,cc.setKmh,axisValue,'previous');
    reference(setpoint>0)=setpoint(setpoint>0);
end
K.sourceMismatch=max(abs(S.target-reference));
K.badRatio=0;
if K.gearError==0
    ratios=P.ctrl.cpc.dep.iT(:);K.badRatio=nnz(abs(ratios(S.gear)-S.ratio)>1e-6);
end
R.k=K;
% Retain local extrema of the main channels and full event peaks.
block=max(1,ceil(n/340));ix=unique([1:block:n n shift' max(1,shift'-1)]);
for key={'speed','error','battery','grade','current','torque','friction','loss','jerk','temp','util'}
    q=S.(key{1});mat=reshape(q(1:floor(n/block)*block),block,[]);
    [~,lo]=min(mat,[],1);[~,hi]=max(mat,[],1);off=(0:size(mat,2)-1)*block;
    ix=[ix off+lo off+hi]; %#ok<AGROW>
end
for j=1:numel(events)
    h=events{j}.index;
    ix=[ix max(1,h-ceil(c.eventWindowSeconds/K.step)):max(1,ceil(.2/K.step)):min(n,h+ceil(c.eventWindowSeconds/K.step)) h]; %#ok<AGROW>
end
if isfield(S,'cruise')
    transitions=find(diff(S.cruise)~=0);
    ix=[ix transitions(:)' transitions(:)'+1];
end
ix=unique(ix);
for key=fieldnames(S)'
    R.trace.(key{1})=round(S.(key{1})(ix),6);
end
    function val=band(x,edges)
        names=cellstr(compose('%g to %g',edges(1:end-1)',edges(2:end)'));
        val=group(discretize(x,[-inf edges inf]),[{sprintf('< %g',edges(1))};names;{sprintf('≥ %g',edges(end))}]);
    end
    function out=group(index,labels)
        index=index(1:end-1);
        ok=index>0 & index<=numel(labels);
        agg=@(x)accumarray(index(ok),x(ok),[numel(labels) 1],@sum,0);
        energy=@(x)agg(dt.*(x(1:end-1)+x(2:end))/7200);
        dkm=agg(diff(km));seconds=agg(dt);power=energy(S.battery);
        out=struct('labels',{labels},'values',[seconds dkm power 100*power./dkm energy(S.loss) energy(S.friction) energy(S.climb) energy(S.aux)]);
    end
    function addMap(label,unit,x,y,z,xs,ys,xName,yName,energy)
        ix1=interp1(x,1:numel(x),clip(xs,x),'nearest');iy=interp1(y,1:numel(y),clip(ys,y),'nearest');
        mask=true(n,1);iz=ones(n,1);volts=0;outside=xs~=clip(xs,x)|ys~=clip(ys,y);
        if strcmp(label,'Gearbox loss')
            iz=S.gear;outside=outside|~ismember(iz,1:3);
        elseif size(z,3)>1
            volts=voltAxis;iz=interp1(volts,1:numel(volts),V,'nearest');outside=outside|S.voltage~=V;
        elseif startsWith(label,'Charge'),mask=S.current>0;
        elseif startsWith(label,'Discharge'),mask=S.current<0;
        end
        for page=1:size(z,3)
            use=mask & iz==page;subs=[iy(use),ix1(use)];
            timeGrid(:,:,page)=accumarray(subs,weights(use),[numel(y),numel(x)]); %#ok<AGROW>
            kwhGrid(:,:,page)=accumarray(subs,weights(use).*energy(use)/3600,[numel(y),numel(x)]); %#ok<AGROW>
        end
        maps{end+1}=struct('name',label,'unit',unit,'x',x,'y',y,'z',z,'time',timeGrid,'energy',kwhGrid,'xName',xName,'yName',yName,'volts',volts,'clipped',nnz(outside&mask));
    end
    function detect(label,mask,metric,unit,minSec)
        [aa,bb,len]=evSegments(t,mask,minSec);
        counts(end+1,:)={label,numel(aa),sum(len),max([0;len])};
        if isempty(aa),return,end
        peak=zeros(size(aa));loc=peak;
        for l=1:numel(aa)
            [peak(l),pos]=max(metric(aa(l):bb(l)));loc(l)=aa(l)+pos-1;
        end
        [~,order]=sort(peak.*max(K.step,len),'descend');
        for l=order(1:min(numel(order),max(1,floor(c.maxEvents/14))))'
            h=loc(l); span=aa(l):min(n,bb(l)+1);
            cause='No request clipping at peak';action='Check route transients and pedal response before changing limits.';
            if high(h)||low(h)
                if pHi(h)||pLo(h),cause='Mechanical power ceiling';
                elseif motHi(h)||motLo(h),cause='Motor torque envelope';
                else,cause='CPC electrical budget';
                end
                action='Compare the active ratio and battery power headroom at equal wheel demand.';
            end
            if startsWith(label,'High ')
                action='Compare load, speed and time in the occupied map cells. A high percentile alone is not a fault.';
            elseif strcmp(label,'Shift reversal'),action='Review shift hysteresis and grade near the reversal.';
            elseif strcmp(label,'Temperature rise'),action='Compare pack Joule heat with cooling and ambient conditions.';
            elseif strcmp(label,'Power imbalance'),action='Audit units, signs and sample alignment before using KPIs.';
            elseif strcmp(label,'Friction braking')
                action='Compare braking demand with the regeneration floor, charge headroom and low-speed blend.';
            elseif strcmp(label,'BMS proximity')
                action='Check the signed current margin against the occupied SOC and temperature cell.';
            elseif strcmp(label,'Downshift')
                action='Compare wheel-force reserve across the shift and check for a quick reversal.';
            end
            events{end+1}=struct('name',label,'start',t(aa(l)),'stop',t(span(end)),'index',h,'time',t(h),'km',km(h), ...
                'peak',peak(l),'unit',unit,'cause',cause,'action',action,'energy',trapz(t(span),S.battery(span))/3600, ...
                'gap',trapz(t(span),S.error(span))/3.6,'heat',trapz(t(span),S.loss(span))/3600, ...
                'friction',trapz(t(span),S.friction(span))/3600);
        end
    end
    function screen(label,fraction,saving,boundary)
        if fraction>0,label=sprintf('%s -%g%%',label,100*fraction);end
        delta=NaN;if K.stored>saving,delta=K.energyWindow*K.km/(K.stored-saving)-K.range;end
        R.sensitivity(end+1,:)={label,boundary,saving,100*saving/K.km,100*saving/K.stored,delta};
    end
end
function y=clip(x,axis)
y=min(axis(end),max(axis(1),x));
end
