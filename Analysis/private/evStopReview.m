function result=evStopReview(L,P,c)
% Plan from the saved route. Measure each stop from the full-rate vehicle log.
result.mode=evRouteMode(P);
result.columns={'Stop','Desired m','Actual m','Error m','Desired s','Actual s','Error s','Still s','Travel m','Status'};
result.note=sprintf(['Actual stop starts at %.2g km/h or below and ends at the first faster sample or log end. ' ...
    'Still s counts standstill only (≤ 0.000001 km/h). Travel m includes approach and departure below the threshold. Errors are actual minus desired.'],c.stopSpeedKmh);
t=L.sec(:); x=L.mec_veh_transPos(:); speed=abs(L.mec_veh_transVel(:))*3.6;
schedule=P.route;
if isfield(P,'bdry') && isfield(P.bdry.env,'road')
    road=P.bdry.env.road;
    points=find(road.s_StopTime>0 | road.mps_SpeedRq==0);
    if road.s_StopTime(1)==0,points(points==1)=[];end
    pos=road.m_Way(points);duration=road.s_StopTime(points);
    arrival=schedule(ismember(P.bdry.env.stationIndex,points) & [true;diff(P.bdry.env.stationIndex)>0],1);
else
    % Legacy schedules repeat the zero-speed station for a dwell.
    [start,finish]=evSegments(schedule(:,1),schedule(:,2)==0,0);
    keep=start>1 | finish>start;
    start=start(keep);finish=finish(keep);
    dist=cumtrapz(schedule(:,1),schedule(:,2)/3.6);
    pos=dist(start);arrival=schedule(start,1);duration=schedule(finish,1)-arrival;
end
[first,last,seconds]=evSegments(t,speed<=c.stopSpeedKmh,0);
used=false(size(first));
rows=cell(numel(pos),numel(result.columns));
for j=1:numel(pos)
    % Match by the controller's active stop or overlap with the scheduled dwell.
    % An unrelated pause must not shift subsequent stop numbers.
    if isfield(L,'env_stopIndex') && strcmp(result.mode,'Distance based')
        active=find(L.env_stopIndex(:)==j & L.env_stopRequest(:)>0);
        if isempty(active),overlap=zeros(size(first));else
            overlap=max(0,min(last,active(end))-max(first,active(1))+1);
        end
    else
        overlap=max(0,min(t(first)+seconds,arrival(j)+duration(j))-max(t(first),arrival(j)));
        if duration(j)==0
            overlap=double(t(first)<=arrival(j)+P.logDt & t(last)>=arrival(j)-P.logDt);
        end
    end
    overlap(used)=0;
    [best,k]=max(overlap);
    label=sprintf('%d',j);
    if j==numel(pos) && schedule(end,2)==0,label=[label ' (end)'];end
    if isempty(best) || best<=0
        status='Missed';
        if (isfield(L,'env_routeComplete') && ~L.env_routeComplete(end) && x(end)<pos(j)) ...
                || (~isfield(L,'env_stopIndex') && arrival(j)>t(end)+P.logDt)
            status='Not reached';
        end
        rows(j,:)={label,pos(j),NaN,NaN,duration(j),NaN,NaN,NaN,NaN,status};
        continue
    end
    used(k)=true;
    actual=x(first(k));travel=x(last(k))-actual;
    samples=first(k):min(last(k),numel(t)-1);
    still=sum((t(samples+1)-t(samples)).*(speed(samples)<=1e-6));
    status='Observed';
    if last(k)==numel(t),status='To log end';end
    if still==0 && duration(j)>0,status='Rolling';end
    rows(j,:)={label,pos(j),actual,actual-pos(j),duration(j),seconds(k),seconds(k)-duration(j),still,travel,status};
end
result.rows=rows;
result.planned=size(rows,1);
result.observed=nnz(used);
if isfield(L,'s_StopTime')
    % Exclude low-speed approach and departure from the actual dwell check.
    [a,b]=evSegments(t,L.s_StopTime(:)>0,0);
    result.dwells=numel(a);
    result.movingDwells=0;
    result.dwellTravel=0;
    for i=1:numel(a)
        ix=a(i):b(i);
        result.movingDwells=result.movingDwells+any(speed(ix)>1e-6);
        result.dwellTravel=result.dwellTravel+sum(abs(diff(x(ix))));
    end
    result.note=sprintf('During scheduled dwell, %d of %d stops had movement (%.4f m total). %s', ...
        result.movingDwells,result.dwells,result.dwellTravel,result.note);
end
end
