% Run this script to edit a simulation snapshot and save a new MAT file.
launchBus(fileparts(mfilename('fullpath')))

function launchBus(folder)
modelDir = fullfile(fileparts(folder),'Modeling');
book = fullfile(modelDir,'EV_Bus_2027_Model_Info.xlsx');
previousPath = path;
restore = onCleanup(@()path(previousPath));
addpath(modelDir)
names = ["Time","Environment","Driver","CPC","Electric Drive","Brakes", ...
    "Mechanical","Battery","BMS","Auxiliary","Brake resistor"];
headers = ["Time","Environment System","Driver System","Common Powertrain Controller System", ...
    "Electric Drive System","Pneumatic Brake System","Mechanical Dynamic System", ...
    "Battery System","Battery Management System","Auxiliary System","Brake Resistor"];
rows = cell(0,5);
groups = [];
for sheet = ["sMP Parameters","Other Parameters"]
    raw = readcell(book,'Sheet',sheet,'Range','B6:F500');
    if sheet=="sMP Parameters"
        % Preserve the workbook snapshot without making metadata into controls.
        [~,isInfo]=evBusMetadata(raw(:,2:3));
        infoRows=raw(isInfo,2:4);
        raw(isInfo,:)=[];
    end
    group = 0;
    for i = 1:size(raw,1)
        if ~ischar(raw{i,1}), continue, end
        idx = find(headers==strtrim(string(raw{i,1})),1);
        if ~isempty(idx), group=idx; continue, end
        if ~ischar(raw{i,2}) && ~ischar(raw{i,3}), continue, end
        assert(group>0,'Unknown subsystem for %s',raw{i,1})
        rows(end+1,:) = raw(i,:); %#ok<AGROW>
        groups(end+1) = group; %#ok<AGROW>
    end
end
evBusParameterUnits([rows(:,2:4);infoRows])
editable = false(size(groups));
for i=1:numel(groups)
    for colNum=[2 4 5]
        if ~ischar(rows{i,colNum}), rows{i,colNum}=''; end
    end
    v=rows{i,3};
    editable(i)=isnumeric(v) || startsWith(strtrim(string(v)),["[","cat("]);
    if editable(i), rows{i,3}=evBusNumeric(v,rows{i,2}); end
end
defaults = rows(:,3);
readRoute=@evBusRoute;
clear restore
% A view binds every editable grid cell to a workbook parameter and index.
views=cell(size(names));
for k=1:numel(names)
    ids=find(groups==k);
    ids=ids(cellfun(@isscalar,rows(ids,3)) | ~editable(ids)');
    if ~isempty(ids), addView(k,char(names(k)+" settings"),'settings',ids,''); end
end
addView(5,'Gear ratios','curve',lookup("iT"),'Gear')
addView(5,'Motor torque limits','curve',lookup(["emot_nTab_1stD","emot_trqMaxRow","emot_trqMinRow"]),'')
for suffix=["mot","inv"]
    mapView(5,["emot_"+suffix+"_pwrLoss","emot_nTab_1stD","emot_trqTab_2nd","emot_vltTab_3rdD"],'Speed (rpm)','Torque (Nm)')
end
mapView(5,["powerLoss_kW","emot_nTab_1stD","inputTorque_Nm","gearNumber"],'Input speed (rpm)','Combined torque (Nm)')
mapView(7,["axleLoss_map_torqueAxleIn_Nm","axleLoss_y_torqueAxleIn_Nm","axleLoss_x_speedAxleOut_rpm"],'Input torque (Nm)','Output speed (rpm)')
for direction=["Charge","Discharge"]
    code="Cha";
    if direction=="Discharge",code="Dch";end
    mapView(8,["ocv"+direction,"tempOcv"+code+"Tab","socOcv"+code+"Tab"],'Temperature (°C)','SOC (%)')
    mapView(8,["res"+code+"Tab","tempRe"+code+"Tab","socRe"+code+"Tab"],'Temperature (°C)','SOC (%)')
    mapView(9,direction+"Limit_"+["Current","Temp","Soc"],'Temperature (°C)','SOC (%)')
end
for k=1:numel(names)
    assert(isequal(unique([views{k}.ids]),find(groups==k)),'Missing settings in %s',names(k))
end
screen=get(groot,'ScreenSize');
sz=min([1190 740],screen(3:4)-[60 100]);
fig=uifigure('Name','EV Bus 2027 | Vehicle configurator','Tag','EVBusSimulation', ...
    'Visible','off','Position',[round((screen(3:4)-sz)/2) sz]);
root=uigridlayout(fig,[3 1],'RowHeight',{36,'1x',40},'Padding',[12 10 12 10],'RowSpacing',8);
head=at(uigridlayout(root,[1 6],'ColumnWidth',{207,39,'1x',137,130,175},'Padding',[0 0 0 0]),1,1);
at(uilabel(head,'Text','Vehicle configurator','FontSize',20,'FontWeight','bold'),1,1);
at(uilabel(head,'Text','Route'),1,2);
routes=dir(fullfile(modelDir,'Route','*.mat'));
files={routes.name};
labels=cell(size(files));
for f=1:numel(files)
    [~,label]=fileparts(files{f});
    labels{f}=strrep(label,'_',' ');
    routePath=fullfile(routes(f).folder,files{f});
    [env,~,kind]=readRoute(routePath);
    labels{f}=sprintf('%s   |   %s   |   %.1f km',labels{f},kind,env.road.m_Way(end)/1000);
end
routeChoice=uidropdown(head,'Items',labels,'ItemsData',files,'Value','Stuttgart_Hamburg.mat','Tag','RouteChoice');

at(routeChoice,1,3);
routeChoice.ValueChangedFcn=@loadRoute;
routeMode=at(uidropdown(head,'Items',{'Time based','Distance based'}, ...
    'ItemsData',{'time','distance'},'Value','distance','Tag','RouteMode', ...
    'Tooltip','Follow elapsed time or actual vehicle position. Distance mode waits at each stop.', ...
    'ValueChangedFcn',@loadRoute),1,4);
cruise=at(uicheckbox(head,'Text','Cruise control','Value',false,'Tag','CruiseEnabled', ...
    'Tooltip','Enable CPC speed control on flagged route sections only.'),1,5);
summary=at(uilabel(head,'HorizontalAlignment','right','FontWeight','bold'),1,6);
tabs=at(uitabgroup(root),2,1);
foot=at(uigridlayout(root,[1 4],'ColumnWidth',{'1x',110,110,150},'Padding',[0 0 0 0]),3,1);
status=at(uilabel(foot,'Text','Changes apply to this session. Excel stays unchanged.', ...
    'WordWrap','on','Tag','RunStatus'),1,1);
counter=at(uilabel(foot,'Text','No edits','HorizontalAlignment','right'),1,2);
at(uibutton(foot,'Text','Reset all','ButtonPushedFcn',@resetAll),1,3);
at(uibutton(foot,'Text','Run and save','FontWeight','bold','Tag','RunBus','ButtonPushedFcn',@runBus),1,4);
panels=gobjects(size(names)); pick=panels; pages=panels; grids=panels; details=panels;
previews=panels; reset=panels; chartToggle=panels; hints=panels; buttons=panels;
binding=cell(size(names)); indices=binding; selection=zeros(size(names));
trip=[];
for k=1:numel(names)
    tab=uitab(tabs,'Title',char(names(k)),'Tag',char(names(k)));
    tab.UserData=k;
    panels(k)=uigridlayout(tab,[5 1],'RowHeight',{32,22,'1x',24,0}, ...
        'RowSpacing',5,'Padding',[10 9 10 6]);
    tool=at(uigridlayout(panels(k),[1 5],'Padding',[0 0 0 0], ...
        'ColumnWidth',{'1x',165,115,140,108},'ColumnSpacing',7),1,1);
    pick(k)=at(uidropdown(tool,'Items',{views{k}.title},'ItemsData',1:numel(views{k}), ...
        'FontWeight','bold','Tag',sprintf('View%d',k),'ValueChangedFcn',@(~,~)show(k)),1,1);
    if isscalar(views{k})
        pick(k).Visible='off';
        at(uilabel(tool,'Text',views{k}.title,'FontWeight','bold','FontSize',16),1,1);
    end
    pages(k)=at(uidropdown(tool,'ValueChangedFcn',@(~,~)populate(k), ...
        'Tag',sprintf('Page%d',k)),1,2);
    chartToggle(k)=at(uibutton(tool,'state','Text','Preview','Value',true,'Tooltip','Toggle plot to expand the editor', ...
        'ValueChangedFcn',@(~,~)layoutView(k)),1,3);
    reset(k)=at(uibutton(tool,'Text','Reset parameter','ButtonPushedFcn',@(~,~)resetOne(k)),1,4);
    buttons(k)=at(uibutton(tool,'Text','Reset tab','ButtonPushedFcn',@(~,~)revert(find(groups==k))),1,5);
    hints(k)=at(uilabel(panels(k)),2,1);
    grids(k)=at(uitable(panels(k),'RowName',{},'Tag',sprintf('Values%d',k), ...
        'CellSelectionCallback',@(~,e)selectCell(k,e.Indices), ...
        'CellEditCallback',@(~,e)editCell(k,e)),3,1);
    details(k)=at(uilabel(panels(k),'FontName','Consolas','FontSize',12),4,1);
    previews(k)=at(uiaxes(panels(k),'Visible','off'),5,1);
    previews(k).Toolbar.Visible='off';
    show(k)
end
tabs.SelectionChangedFcn=@(~,event)show(event.NewValue.UserData);
loadRoute()
fig.Visible='on';

    function id=lookup(fields)
        id=zeros(1,numel(fields));
        for ii=1:numel(fields)
            id(ii)=find(endsWith(string(rows(:,2)),"."+fields(ii)));
        end
    end

    function mapView(k,fields,y,x)
        ids=lookup(fields);
        addView(k,sprintf('%s (%s)',rows{ids(1),1},rows{ids(1),4}),'map',ids,[y ' down   /   ' x ' across'])
    end

    function addView(k,titleText,kind,ids,hint)
        item=struct('title',titleText,'kind',kind,'ids',ids,'hint',hint);
        views{k}=[views{k} item];
    end

    function loadRoute(~,~)
        [~,trip]=readRoute(fullfile(modelDir,'Route',routeChoice.Value));
        summary.Text=sprintf('%.1f km  |  %.0f min plan',trapz(trip(:,1),trip(:,2))/3600,trip(end,1)/60);
        drawPreview(tabs.SelectedTab.UserData)
    end

    function show(k)
        view=views{k}(pick(k).Value);
        is3D=numel(view.ids)==4 && strcmp(view.kind,'map');
        if k==5 && ~isequal(chartToggle(k).UserData,pick(k).Value)
            chartToggle(k).Value=size(rows{view.ids(1),3},1)<16;
            chartToggle(k).UserData=pick(k).Value;
        end
        pages(k).Visible=matlab.lang.OnOffSwitchState(is3D);
        if is3D
            axisValues=rows{view.ids(4),3};
            old=pages(k).Value;
            if ~isnumeric(old) || isempty(old),old=1;end
            pages(k).ItemsData=[];
            label='Voltage   %g V';
            if endsWith(rows{view.ids(4),2},'.gearNumber'),label='Gear   %g';end
            pages(k).Items=compose(label,axisValues(:));
            pages(k).ItemsData=1:numel(axisValues);
            pages(k).Value=min(old,numel(axisValues));
        end
        populate(k)
    end

    function populate(k)
        view=views{k}(pick(k).Value); ids=view.ids; grid=grids(k);
        switch view.kind
            case 'settings'
                data=rows(ids,[1 3 4 3 5]);
                data(:,4)=defaults(ids);
                cols={'Parameter','Value','Unit','Excel value','Definition'};
                widths={'2x',115,90,115,'4x'};
                canEdit=[false true false false false];
                idsByCell=repmat(ids(:),1,5); ix=ones(size(data));
                hints(k).Text='Double-click a value to edit it. Select a row to see its MATLAB field.';
                if ~any(editable(ids))
                    data=data(:,[1 2 3 5]);cols={'Parameter','Source','Unit','Definition'};
                    widths={'2x','2x',75,'4x'};canEdit=false;
                    hints(k).Text='The loss reserve includes drive maps and cable heat. The recuperation limit changes during the run.';
                end
            case 'curve'
                m=numel(rows{ids(1),3});
                data=zeros(m,numel(ids));
                cols=cell(1,numel(ids));
                for j=1:numel(ids)
                    data(:,j)=rows{ids(j),3}(:);
                    cols{j}=sprintf('%s (%s)',rows{ids(j),1},rows{ids(j),4});
                end
                idsByCell=repmat(ids,m,1); ix=repmat((1:m)',1,numel(ids));
                canEdit=true; widths=repmat({'1x'},1,numel(ids));
                hints(k).Text='Edit the speed and torque limits together. Speed also sets the rows of both loss maps.';
                if isscalar(ids)
                    hints(k).Text='Enter one ratio per gear, in descending order from first to third.';
                end
            case 'map'
                z=rows{ids(1),3}; y=rows{ids(2),3}; x=rows{ids(3),3};
                page=1;
                if numel(ids)==4,page=pages(k).Value;end
                block=z(:,:,page); [m,n]=size(block);
                data=num2cell([0 x(:)';y(:) block]);
                idsByCell=[0 repmat(ids(3),1,n);repmat(ids(2),m,1) repmat(ids(1),m,n)];
                ix=[0 1:n;(1:m)' reshape(1:m*n,m,n)+(page-1)*m*n];
                if numel(ids)==4 && endsWith(rows{ids(4),2},'.gearNumber')
                    data{1,1}=sprintf('Gear %d',page);
                    helper='Loss in kW. Speed rows are shared with motor maps.';
                elseif numel(ids)==4
                    data{1,1}=rows{ids(4),3}(page);
                    idsByCell(1,1)=ids(4);ix(1,1)=page;
                    helper='Top left edits the selected voltage (V).';
                else
                    data{1,1}='Axes';
                    helper='Edit the bold breakpoints or any map value.';
                end
                hints(k).Text=[view.hint '      |      ' helper];
                cols={};canEdit=true;widths=[{88} repmat({'1x'},1,n)];
        end
        binding{k}=idsByCell; indices{k}=ix;
        if isnumeric(data), data=num2cell(data);end
        numeric=cellfun(@isnumeric,data);
        data(numeric)=cellfun(@(x)sprintf('%.12g',x),data(numeric),'UniformOutput',false);
        removeStyle(grid)
        grid.ColumnEditable=false; grid.ColumnWidth='auto';grid.ColumnName=cols;
        grid.Data=data;grid.ColumnWidth=widths;grid.ColumnEditable=canEdit;
        grid.RowName={};
        if strcmp(view.kind,'curve'),grid.RowName='numbered';end
        if ~strcmp(view.kind,'settings')
            markCells(k)
        elseif any(canEdit)
            addStyle(grid,uistyle('FontWeight','bold'),'column',2);
        end
        selection(k)=ids(1);
        updateState(k)
        layoutView(k)
    end
    function markCells(k)
        removeStyle(grids(k))
        addStyle(grids(k),uistyle('HorizontalAlignment','right'))
        if strcmp(views{k}(pick(k).Value).kind,'map')
            addStyle(grids(k),uistyle('FontWeight','bold'),'row',1);
            addStyle(grids(k),uistyle('FontWeight','bold'),'column',1);
        end
        ref=binding{k};
        pos=indices{k};
        changed=false(size(ref));
        for param=unique(ref(ref>0))'
            mask=ref==param;
            changed(mask)=rows{param,3}(pos(mask))~=defaults{param}(pos(mask));
        end
        [r,c]=find(changed);
        if ~isempty(r)
            addStyle(grids(k),uistyle('FontAngle','italic','FontWeight','bold'),'cell',[r c]);
        end
    end

    function selectCell(k,pos)
        if isempty(pos),return,end
        id=binding{k}(pos(end,1),pos(end,2));
        if id>0
            selection(k)=id;
            updateState(k)
            if editable(id)
                idx=indices{k}(pos(end,1),pos(end,2));
                details(k).Text=sprintf('%s    |    Excel value   %.12g',details(k).Text,defaults{id}(idx));
            end
        end
    end

    function editCell(k,e)
        pos=e.Indices;
        id=binding{k}(pos(1),pos(2));
        if id==0 || ~editable(id),populate(k);return,end
        val=e.NewData;
        if ischar(val)||isstring(val), val=str2double(val);end
        if ~isnumeric(val)||~isscalar(val)||~isreal(val)||~isfinite(val)
            populate(k)
            uialert(fig,'Enter a finite real number.','Invalid value')
            return
        end
        idx=indices{k}(pos(1),pos(2));
        rows{id,3}(idx)=val;
        if endsWith(rows{id,2},'emot_vltTab_3rdD')
            show(k)
        else
            grids(k).Data{pos(1),pos(2)}=sprintf('%.12g',val);
            if ~strcmp(views{k}(pick(k).Value).kind,'settings')
                markCells(k)
            end
        end
        selection(k)=id;
        updateState(k)
        drawPreview(k)
        status.Text='Edits apply to the next run. Excel stays unchanged.';
    end

    function updateState(k)
        id=selection(k);
        changed=~cellfun(@isequal,defaults,rows(:,3));
        count=nnz(changed);
        counter.Text=sprintf('%d edited',count);
        reset(k).Enable=matlab.lang.OnOffSwitchState(changed(id));
        reset(k).Tooltip=['Restore ' rows{id,1}];
        buttons(k).Enable=matlab.lang.OnOffSwitchState(any(changed(groups==k)));
        details(k).Text=strtrim(sprintf('%s    %s',rows{id,1},rows{id,2}));
        details(k).Tooltip=rows{id,5};
        view=views{k}(pick(k).Value);
        if strcmp(view.kind,'settings') && any(editable(view.ids))
            label=string(rows(view.ids,1));
            mask=changed(view.ids);
            label(mask)="* "+label(mask);
            if ~isequal(string(grids(k).Data(:,1)),label)
                grids(k).Data(:,1)=cellstr(label);
            end
        end
        tab=panels(k).Parent;
        if any(changed(groups==k)),tab.Title=names(k)+" *";else,tab.Title=names(k);end
    end

    function resetOne(k)
        revert(selection(k))
    end

    function revert(ids)
        rows(ids,3)=defaults(ids);
        for j=unique(groups(ids)),show(j);end
        status.Text='Restored the selected settings from the launch defaults.';
    end

    function resetAll(~,~)
        cruise.Value=false;
        revert(1:size(rows,1))
    end

    function layoutView(k)
        enabled=chartToggle(k).Value;
        if enabled
            h=44+size(grids(k).Data,1)*24;
            if h>232,h='3.2x';end
            panels(k).RowHeight={32,22,h,24,'2x'};
        else
            panels(k).RowHeight={32,22,'1x',24,0};
        end
        previews(k).Visible=matlab.lang.OnOffSwitchState(enabled);
        drawPreview(k)
    end

    function drawPreview(k)
        if isempty(trip) || tabs.SelectedTab.UserData~=k,return,end
        ax=previews(k);
        cla(ax)
        if ~chartToggle(k).Value,return,end
        view=views{k}(pick(k).Value); ids=view.ids;
        switch view.kind
            case 'map'
                page=1;if numel(ids)==4,page=pages(k).Value;end
                z=rows{ids(1),3}(:,:,page);
                x=rows{ids(3),3}; y=rows{ids(2),3};
                plot(ax,x(:),z','LineWidth',1.25)
                xlabel(ax,rows{ids(3),1}+" ("+string(rows{ids(3),4})+")")
                ylabel(ax,rows{ids(1),4})
                title(ax,sprintf('%s   |   %d curves from %g to %g %s',rows{ids(1),1},numel(y),min(y),max(y),rows{ids(2),4}))
            case 'curve'
                if isscalar(ids)
                    bar(ax,rows{ids(1),3});xlabel(ax,'Gear');ylabel(ax,'Ratio')
                else
                    plot(ax,rows{ids(1),3},[rows{ids(2),3} rows{ids(3),3}],'.-','LineWidth',1.5)
                    xlabel(ax,'Motor speed (rpm)');ylabel(ax,'Torque (Nm)')
                end
                title(ax,view.title)
            case 'settings'
                col=2;unit='km/h';metric='Target speed';
                if k==2 || k==8,col=4;unit='°C';metric='Ambient temperature';end
                if k==7 || k==6,col=3;unit='%';metric='Road grade';end
                if strcmp(routeMode.Value,'distance')
                    plot(ax,cumtrapz(trip(:,1),trip(:,2))/3600,trip(:,col),'LineWidth',1.1)
                    xlabel(ax,'Distance (km)')
                else
                    plot(ax,trip(:,1)/60,trip(:,col),'LineWidth',1.1)
                    xlabel(ax,'Elapsed time (min)')
                end
                ylabel(ax,unit)
                title(ax,[metric ' along the selected route'])
        end
        grid(ax,'on')
        axis(ax,'padded')
        xlim(ax,'tight')
    end

    function runBus(~,~)
        dlg=uiprogressdlg(fig,'Title','EV Bus 2027','Message','Checking parameters...', ...
            'Indeterminate','on');
        done=onCleanup(@()close(dlg));
        try
            oldPath=path;
            undoPath=onCleanup(@()path(oldPath));
            addpath(modelDir)
            sMP=evBusInit([rows(editable,2:3);infoRows(:,1:2)],routeChoice.Value,routeMode.Value,cruise.Value);
            [~,tripName]=fileparts(sMP.routeFile);
            mdl='EV_Bus_2027';
            file=fullfile(modelDir,[mdl '.slx']);
            cfg=Simulink.fileGenControl('getConfig');
            undoCache=onCleanup(@()Simulink.fileGenControl('setConfig','config',cfg));
            Simulink.fileGenControl('set','CacheFolder',fullfile(tempdir,'EVBus2027Cache'),'createDir',true);
            if ~bdIsLoaded(mdl), load_system(file); end
            assert(strcmpi(get_param(mdl,'FileName'),file),'Another EV_Bus_2027 model is loaded.')
            assert(strcmp(get_param(mdl,'SimulationStatus'),'stopped'),'The bus model is already running.')
            dlg.Message=['Simulating ' strrep(tripName,'_',' ') '...'];
            drawnow
            % Override callbacks for this run only. Use returned arrays, never stale base data.
            in=Simulink.SimulationInput(mdl);
            in=in.setVariable('sMP',sMP);
            in=in.setModelParameter('InitFcn','','StopFcn','','ReturnWorkspaceOutputs','on');
            result=sim(in);
            logout=evBusLog(result,sMP);
            t=logout.sec;
            count=floor(sMP.route(end,1)/sMP.logDt+1e-8)+1;
            assert((sMP.distanceMode || numel(t)==count) && t(1)==0 && all(abs(diff(t)-sMP.logDt)<1e-8),'Incomplete time log.')
            for field=fieldnames(logout)'
                x=logout.(field{1});
                assert(isequal(size(x),size(t)) && all(isfinite(x)),'Invalid signal %s.',field{1})
            end
            dlg.Message='Saving logged signals and parameters...';
            drawnow
            filename=['EV_Bus_2027_' tripName '_' sMP.routeMode '_' char(datetime('now','Format','yyyyMMdd_HHmmss_SSS')) '.mat'];
            resultDir=fullfile(folder,'Results');
            if ~isfolder(resultDir),mkdir(resultDir);end
            target=fullfile(resultDir,filename);
            assert(~isfile(target),'Output already exists. Please run again.')
            save(target,'logout','sMP','-v7.3')
            status.Text=sprintf('Saved %s   |   %.3f km   |   Final SOC %.2f%%',filename, ...
                logout.mec_veh_transPos(end)/1000,logout.HVB_SOC_Actl(end));
            status.Tooltip=target;
            if sMP.distanceMode && ~logout.env_routeComplete(end)
                status.Text=['Route incomplete. Time limit reached. ' status.Text];
            end
        catch err
            status.Text=['Run failed. ' err.message];
            clear done
            uialert(fig,err.message,'Simulation failed')
        end
    end
end

function obj=at(obj,r,c)
obj.Layout.Row=r;
obj.Layout.Column=c;
end
