function [env,cycle,kind,context]=evBusRoute(file)
% Convert distance stations and dwell durations into a time-based drive cycle.
data=load(file,'sMP');
road=data.sMP.bdry.env.road;
x=road.m_Way;v=road.mps_SpeedRq;stop=road.s_StopTime;grade=road.pct_Slope;
% Legacy user routes without a cruise schedule remain driver-controlled.
if ~isfield(road,'sta_CCFlag'),road.sta_CCFlag=zeros(size(x));end
flag=road.sta_CCFlag;
validateattributes(flag,{'numeric','logical'},{'real','column','finite','numel',numel(x)},file,'sta_CCFlag')
assert(all(flag==0 | flag==1),'sta_CCFlag must contain only 0 or 1.')
assert(~flag(end) && ~any(flag(1:end-1) & (v(1:end-1)==0 | v(2:end)==0)), ...
    'Switch off cruise control before stops and at the destination.')
road.sta_CCFlag=double(flag);
for field={'m_Way','mps_SpeedRq','s_StopTime','pct_Slope'}
    validateattributes(road.(field{1}),{'double'},{'column','finite','real','numel',numel(x)},file,field{1})
end
validateattributes(road.altitude_abs_startPos_m,{'double'},{'scalar','real','finite'})
assert(numel(x)>=2 && x(1)==0 && all(diff(x)>0),'Distance must increase from zero in metres.')
assert(all(v>=0 & stop>=0) && all(v(stop>0)==0),'Dwell requires zero speed. Speed and dwell must be nonnegative.')
pair=v(1:end-1)+v(2:end);
assert(all(pair>0),'Provide a moving waypoint between consecutive stops.')
% At a stop, repeat the zero-speed station at departure.
idx=repelem((1:numel(x))',1+(stop>0));
delta=zeros(numel(idx)-1,1);
moving=diff(idx)>0;
delta(moving)=2*diff(x)./pair;
delta(~moving)=stop(stop>0);
t=[0;cumsum(delta)];
[~,key]=fileparts(file);
support=fullfile(fileparts(mfilename('fullpath')),'RouteSupport.mat');
context=[];kind='Custom';ambient=20*ones(size(t));
if isfile(support) && ismember(key,who('-file',support))
    values=load(support,key);context=values.(key);
    kind=context.source.kind;
    % Retain exact timestamps when the reconstructed schedule differs only by roundoff.
    if isequal(size(t),size(context.time_s)) && max(abs(t-context.time_s))<1e-7
        t=context.time_s;ambient=context.ambient_C;
    else
        ambient=interp1(context.time_s,context.ambient_C,min(t,context.time_s(end)));
    end
else
    warning('EVBus:Weather','No weather profile for %s. Assuming 20 degrees C.',key)
end
env=struct('road',road,'stationIndex',idx);
cycle=[t v(idx)*3.6 grade(idx) ambient];
end
