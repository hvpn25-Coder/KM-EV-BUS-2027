function info=evRoute(P,base)
info=struct('name','Unmatched schedule','kind','Saved driving cycle','geo',[], ...
    'source','No exact route match. Distance and grade come from the simulation.');
files=dir(fullfile(base,'Route','*.mat'));
if isfield(P,'routeFile')
    [~,name]=fileparts(P.routeFile); info.name=strrep(name,'_',' ');
    files=files(strcmp({files.name},P.routeFile));
end
oldPath=path;restore=onCleanup(@()path(oldPath)); %#ok<NASGU>
addpath(base)
for f=files'
    [env,cycle,kind,context]=evBusRoute(fullfile(f.folder,f.name));
    if isempty(context) || ~isequal(size(cycle),size(P.route)) || any(abs(cycle-P.route)>1e-8,'all'),continue,end
    [~,name]=fileparts(f.name); info.name=strrep(name,'_',' ');
    if ismember(string(name),["Stuttgart_Hamburg","Florence_Siena","Innertkirchen_Oberwald"])
        info.name=strrep(name,'_',' to ');
    end
    x=context.map;km=x.distance_m/1000;
    if isfield(P,'bdry'),env=P.bdry.env;end
    h=x.elevation_m-x.elevation_m(1)+env.road.altitude_abs_startPos_m;
    info.kind=kind;
    if isfield(context.source,'departureUTC')
        info.source=[context.source.departureUTC ' · OSRM / OpenStreetMap contributors (ODbL). Mapzen terrain and Open-Meteo historical weather. Modeled speeds and stops.'];
    else
        info.source=['OSRM / OpenStreetMap contributors (ODbL). Mapzen terrain. ' context.source.assumptions];
    end
    idx=unique(round(linspace(1,numel(h),min(2200,numel(h)))));
    info.geo=round([km(idx(:)),x.latitude_deg(idx(:)),x.longitude_deg(idx(:)),h(idx(:))],5);
    return
end
end
