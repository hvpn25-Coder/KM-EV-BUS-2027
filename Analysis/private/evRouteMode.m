function mode=evRouteMode(P)
% Runs saved before the mode selector used the timed schedule.
if isfield(P,'routeMode')
    mode=validatestring(P.routeMode,{'distance','time'});
elseif isfield(P,'distanceMode')
    if P.distanceMode,mode='distance';else,mode='time';end
else
    mode='Time based (legacy)';
    return
end
if strcmp(mode,'distance'),mode='Distance based';else,mode='Time based';end
end
