function info=evRoute(P,base)
info=struct('name','Unmatched schedule','kind','Saved driving cycle','geo',[], ...
    'source','No exact route match. Distance and grade come from the simulation.');
files=dir(fullfile(base,'Route','*.mat'));
if isfield(P,'routeFile')
    [~,name]=fileparts(P.routeFile); info.name=strrep(name,'_',' ');
    files=files(strcmp({files.name},P.routeFile));
end
for f=files'
    a=load(fullfile(f.folder,f.name));
    if ~isfield(a,'route') || ~isequaln(a.route,P.route),continue,end
    [~,name]=fileparts(f.name); info.name=strrep(name,'_',' ');
    if ismember(string(name),["Stuttgart_Hamburg","Florence_Siena","Innertkirchen_Oberwald"])
        info.name=strrep(name,'_',' to ');
    end
    if isfield(a,'geo')
        x=a.geo; h=x.elevation_m;km=x.distance_m/1000;
        info.kind=a.routeInfo.kind;
        info.source=[a.routeInfo.departureUTC ' · OSRM / OpenStreetMap contributors (ODbL). Mapzen terrain and Open-Meteo historical weather. Modeled speeds and stops.'];
    elseif isfield(a,'terrain_m')
        x=a;h=a.terrain_m;km=a.distance_km;
        info.kind='A81 / A7 corridor';
        info.source=['OSRM / OpenStreetMap contributors (ODbL). Mapzen terrain. ' a.assumptions];
    else
        return
    end
    idx=unique(round(linspace(1,numel(h),min(2200,numel(h)))));
    info.geo=round([km(idx(:)),x.latitude_deg(idx(:)),x.longitude_deg(idx(:)),h(idx(:))],5);
    return
end
end
