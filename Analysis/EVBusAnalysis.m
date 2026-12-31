function EVBusAnalysis
% Select saved EV bus simulations, a baseline and report options.
root=fileparts(mfilename('fullpath'));
simDir=fullfile(fileparts(root),'Simulation');
modelDir=fullfile(fileparts(root),'Modeling');
browseDir=fullfile(simDir,'Results');
if ~isfolder(browseDir),browseDir=simDir;end
c=jsondecode(fileread(fullfile(root,'Config','analysis.json')));
targetFile=fullfile(root,'Config','EngineeringTargets.xlsx');
c.targets=evTargets(targetFile);
paths={};output=fullfile(root,'Results');
fig=uifigure('Tag','EVBusAnalysis','Name','EV Bus 2027 | Engineering analysis','Visible','off','Position',[95 70 1110 720]);
grid=uigridlayout(fig,[6 1],'RowHeight',{36,32,'1x',30,32,40},'Padding',[16 12 16 14]);
titleRow=uigridlayout(grid,[1 3],'ColumnWidth',{'1x',140,130},'Padding',[0 0 0 0]);
uilabel(titleRow,'Text','Vehicle energy and performance review','FontSize',20,'FontWeight','bold');
uibutton(titleRow,'Text','Add MAT files','ButtonPushedFcn',@browse);
uibutton(titleRow,'Text','Refresh folder','ButtonPushedFcn',@discover);
baseRow=uigridlayout(grid,[1 3],'ColumnWidth',{130,'1x',205},'Padding',[0 0 0 0]);
uilabel(baseRow,'Text','Reference run','FontWeight','bold');
baseline=uidropdown(baseRow,'Tag','Reference','ValueChangedFcn',@setBase);
modeLabel=uilabel(baseRow,'Tag','ReferenceMode','FontWeight','bold');
tabs=uitabgroup(grid);
choose=uitab(tabs,'Title','Simulation results');
cg=uigridlayout(choose,[3 1],'RowHeight',{24,'1x',25});
uilabel(cg,'Text','Select one or more completed simulations. The reference is included automatically.');
list=uitable(cg,'Tag','RunList','ColumnName',{'Include','MAT file','Mode','Size (MB)','Location'}, ...
    'ColumnEditable',[true false false false false],'ColumnFormat',{'logical','char','char','numeric','char'}, ...
    'ColumnWidth',{75,'3x',155,95,'2x'},'RowName',{},'CellEditCallback',@changed);
uilabel(cg,'Text','Vehicle settings come from saved sMP. Engineering targets come from Excel.');
overviewTab=uitab(tabs,'Title','Run overview','Tag','RunOverview');
ogView=uigridlayout(overviewTab,[3 1],'RowHeight',{32,'1x',40});
overviewTitle=uilabel(ogView,'FontWeight','bold','FontSize',15);
overviewTable=uitable(ogView,'Tag','OverviewTable','RowName',{}, ...
    'ColumnName',{'Measure','Reference run','Context'},'ColumnWidth',{'4x','3x','6x'});
overviewNote=uilabel(ogView,'WordWrap','on');
stopTab=uitab(tabs,'Title','Stop comparison','Tag','StopComparison');
stopLayout=uigridlayout(stopTab,[3 1],'RowHeight',{30,'1x',48});
stopTitle=uilabel(stopLayout,'FontWeight','bold','FontSize',15,'Tag','StopTitle');
stopTable=uitable(stopLayout,'Tag','StopTable','RowName',{}, ...
    'ColumnWidth',{85,'1x','1x','1x','1x','1x','1x','1x','1x',115});
stopNote=uilabel(stopLayout,'WordWrap','on');
preview=uitab(tabs,'Title','Signal review','Tag','SignalPreview');
pg=uigridlayout(preview,[2 1],'RowHeight',{32,'1x'});
toolbar=uigridlayout(pg,[1 3],'ColumnWidth',{165,'1x',125},'Padding',[0 0 0 0]);
filter=uidropdown(toolbar,'Items',{'Electric drive','Battery'},'Tag','SignalGroup','ValueChangedFcn',@showSignals);
caption=uilabel(toolbar,'Text','Select a reference simulation.');
uibutton(toolbar,'Text','Refresh signals','ButtonPushedFcn',@readSignals);
signalTable=uitable(pg,'Tag','SignalTable','ColumnName',{'Measure','Signal','Unit','Minimum','Maximum','Source'}, ...
    'ColumnWidth',{210,330,65,100,100,215},'RowName',{});
previewRows=cell(0,7);
gearTab=uitab(tabs,'Title','Gearbox losses','Tag','GearLossTab');
gg=uigridlayout(gearTab,[4 1],'RowHeight',{32,115,28,'1x'});
gearStatus=uilabel(gg,'Text','Select a reference run.');
gearTable=uitable(gg,'Tag','GearTotals','RowName',{}, ...
    'ColumnName',{'Gear','Minutes','Drive loss (kWh)','Regen loss (kWh)','Total (kWh)','Peak (kW)','Peak |Nm|','Peak rpm'}, ...
    'ColumnWidth',{65,95,'1x','1x',110,110,110,110});
gearBar=uigridlayout(gg,[1 2],'ColumnWidth',{150,'1x'},'Padding',[0 0 0 0]);
gearPick=uidropdown(gearBar,'Tag','GearPage','Items',{'Gear 1','Gear 2','Gear 3'},'ItemsData',1:3,'ValueChangedFcn',@gearPage);
uilabel(gearBar,'Text','Saved loss map (kW)     |     Rows are input rpm, columns are combined input torque (Nm).');
gearGrid=uitable(gg,'Tag','GearMap','ColumnWidth','auto');
gearData=[];
tabs.SelectionChangedFcn=@readSignals;
sections=uitab(tabs,'Title','Report sections');
sg=uigridlayout(sections,[6 3],'RowHeight',repmat({'1x'},1,6));
ids={'Configuration','Route','Consumption','Energy','Battery','BMS','Drive','Gears','Dynamics','Driver','Performance','Braking','Auxiliary','Diagnostics','Sensitivity','Comparison','Actions'};
labels={'Vehicle configuration','Route and duty cycle','Consumption and range','Energy balance','Battery and thermal','BMS limits','Motors, inverters and cables','Gears and final drive','Road loads','Speed tracking','Vehicle capability','Brake recovery','Auxiliary loads','Diagnostic events','Sensitivity estimates','Run comparison','Recommendations'};
checks=gobjects(size(ids));
for j=1:numel(ids),checks(j)=uicheckbox(sg,'Text',labels{j},'Value',true);end
uilabel(sg,'Text','Overview, quality and methods always included.','WordWrap','on');
opts=uitab(tabs,'Title','Targets and assumptions');
og=uigridlayout(opts,[2 1],'RowHeight',{54,'1x'});
bar=uigridlayout(og,[1 3],'ColumnWidth',{'1x',145,145},'Padding',[0 4 0 4]);
uilabel(bar,'Text','Mixed duty assumptions. Save Excel edits and reload to replace temporary target edits. GUI values apply to this report only. Leave a target blank to skip it.','WordWrap','on');
uibutton(bar,'Text','Open Excel targets','ButtonPushedFcn',@(~,~)winopen(targetFile));
uibutton(bar,'Text','Reload targets','Tag','ReloadTargets','ButtonPushedFcn',@reloadTargets);
targetNames={'consumption','rmse','temperature','capture','currentUtil','efficiency','jerk','shiftsPerKm'};
descriptions={'Maximum terminal consumption (kWh/100 km)','Maximum speed RMS error (km/h)','Maximum pack temperature (°C)','Minimum braking capture (%)','Maximum BMS utilization (%)','Minimum traction efficiency (%)','Maximum RMS jerk (m/s³)','Maximum shifts/km'};
extra={'socFloor','socCeiling','passengers','speedTolerance','nearLimit','balanceTolerancePct','segmentKm','eventWindowSeconds','minEventSeconds','gearHuntSeconds','lowEfficiencyPct','lossPercentile'};
tdata=cell(numel(targetNames)+numel(extra),3);
for j=1:numel(targetNames)
    key=targetNames{j};tdata(j,:)={'Target',descriptions{j},targetText(c.targets.(key))};
end
for j=1:numel(extra)
    tdata(numel(targetNames)+j,:)={'Setting',extra{j},num2str(c.(extra{j}))};
end
values=uitable(og,'Tag','TargetTable','Data',tdata,'ColumnName',{'Type','Metric','Value'},'ColumnWidth',{110,'1x',160}, ...
    'ColumnEditable',[false false true],'RowName',{});
folderRow=uigridlayout(grid,[1 2],'ColumnWidth',{130,'1x'},'Padding',[0 0 0 0]);
uibutton(folderRow,'Text','Output folder','ButtonPushedFcn',@pickFolder);
displayFolder=uieditfield(folderRow,'text','Value',output,'Editable','off');
auto=uicheckbox(grid,'Value',true,'Text','Open the finished HTML in the default web browser','Tag','AutoOpen');
bottom=uigridlayout(grid,[1 2],'ColumnWidth',{'1x',205},'Padding',[0 0 0 0]);
status=uilabel(bottom,'WordWrap','on','Tag','ReportStatus');
uibutton(bottom,'Text','Generate HTML report','Tag','Generate','FontWeight','bold','ButtonPushedFcn',@generate);
discover()
fig.Visible='on';

    function readSignals(~,~)
        if isempty(paths)
            modeLabel.Text='';
        else
            modeLabel.Text=['Mode   ' list.Data{baseline.Value,3}];
        end
        if tabs.SelectedTab==overviewTab
            overviewTable.Data={};overviewTitle.Text='Select a reference run.';overviewNote.Text='';
            if isempty(paths),return,end
            try
                overviewTitle.Text='Checking the reference run...';drawnow limitrate nocallbacks
                snapshot=load(paths{baseline.Value},'logout','sMP');
                result=evAnalyze(snapshot.logout,snapshot.sMP,c,modelDir);
                overviewTitle.Text=sprintf('%s   |   %s',result.route.name,result.stopReview.mode);
                overviewTable.Data=result.overview.rows;
                overviewNote.Text=sprintf('%d of %d stops observed. Maximum DC balance error %.3g kW. See Signal review for channel names and units.', ...
                    result.stopReview.observed,result.stopReview.planned,result.k.dcResidual);
                if result.overview.capacityError>0 || result.k.aliasError>1e-5
                    overviewNote.Text='Check the saved capacity fields and signal aliases before interpreting these results.';
                end
            catch err
                overviewTitle.Text='Unable to analyze this reference run.';overviewNote.Text=err.message;
            end
            return
        end
        if tabs.SelectedTab==stopTab
            stopTable.Data={};stopNote.Text='';stopTitle.Text='Select a reference run.';
            if isempty(paths),return,end
            try
                snapshot=load(paths{baseline.Value},'logout','sMP');
                stats=evStopReview(snapshot.logout,snapshot.sMP,c);
                stopTitle.Text=sprintf('%s    |    %d of %d planned stops observed',stats.mode,stats.observed,stats.planned);
                stopNote.Text=stats.note;
                stopTable.ColumnName=stats.columns;
                data=stats.rows;
                for col=2:9
                    for row=1:size(data,1)
                        value=data{row,col};
                        if isnan(value),data{row,col}='—';else,data{row,col}=sprintf('%.3f',value);end
                    end
                end
                stopTable.Data=data;
            catch err
                stopTitle.Text='Stop comparison unavailable';stopNote.Text=err.message;
            end
            return
        end
        if tabs.SelectedTab==gearTab
            gearData=[];gearPick.Enable='off';gearGrid.Data=[];gearTable.Data=[];
            gearGrid.ColumnName={};gearGrid.RowName={};
            if isempty(paths),gearStatus.Text='Select a reference run.';return,end
            try
                snapshot=load(paths{baseline.Value},'logout','sMP');
                summary=evGearSummary(snapshot.logout,snapshot.sMP);
                gearTable.Data=round(summary.byGear,5);
                gearStatus.Text=sprintf('Total gearbox loss %.4f kWh. No calibration map in this historical run.',sum(summary.byGear(:,5)));
                if summary.mapped
                    gearData=snapshot.sMP.phys.hvs;
                    gearStatus.Text=sprintf('Total gearbox loss %.4f kWh     |     Peak %.3f kW     |     Maximum map error %.3g kW', ...
                        sum(summary.byGear(:,5)),max(summary.byGear(:,6)),summary.mapError);
                    gearPick.Enable='on';gearPage()
                end
            catch err
                gearStatus.Text=err.message;
            end
            return
        end
        if tabs.SelectedTab~=preview,return,end
        previewRows=cell(0,7);
        signalTable.Data=cell(0,6);
        if isempty(paths),caption.Text='Select a reference simulation.';return,end
        try
            caption.Text='Reading the reference log...';drawnow limitrate nocallbacks
            saved=load(paths{baseline.Value},'logout','sMP');
            previewRows=evSignalReview(saved.logout,modelDir,[],saved.sMP);
            groups=unique(previewRows(:,1),'stable');
            if ~isempty(groups)
                groups(strcmp(groups,'Drive'))={'Electric drive'};
                filter.Items=groups;
            end
            showSignals()
        catch err
            caption.Text=err.message;caption.Tooltip=err.message;
        end
    end
    function gearPage(varargin)
        if isempty(gearData),return,end
        gearGrid.Data=gearData.gbx.powerLoss_kW(:,:,gearPick.Value);
        gearGrid.RowName=cellstr(compose('%g rpm',gearData.drvEmot.emot_nTab_1stD(:)));
        gearGrid.ColumnName=cellstr(compose('%g',gearData.gbx.inputTorque_Nm(:)));
    end
    function showSignals(varargin)
        group=filter.Value;
        if strcmp(group,'Electric drive'),group='Drive';end
        mask=strcmp(previewRows(:,1),group);
        signalTable.Data=previewRows(mask,2:7);
        caption.Text=sprintf('Reference run    %d signals    |    %d legacy names or units    |    %d unavailable', ...
            nnz(mask),nnz(startsWith(previewRows(mask,7),'Legacy')),nnz(strcmp(previewRows(mask,7),'Unavailable')));
    end
    function s=targetText(v)
        s='';if ~isnan(v),s=num2str(v,15);end
    end
    function reloadTargets(~,~)
        try
            c.targets=evTargets(targetFile);
            for ix=1:numel(targetNames)
                values.Data{ix,3}=targetText(c.targets.(targetNames{ix}));
            end
            status.Text='Reloaded targets from EngineeringTargets.xlsx.';
        catch err
            uialert(fig,err.message,'Cannot reload targets')
        end
    end
    function discover(~,~)
        paths=evFindRuns(simDir);
        fillList(1)
    end
    function browse(~,~)
        [names,folder]=uigetfile('*.mat','Choose saved simulations',browseDir,'MultiSelect','on');
        if isequal(names,0),return,end
        old=find(cell2mat(list.Data(:,1)));
        files=fullfile(folder,cellstr(names));
        paths=unique([paths(:);files(:)],'stable')';
        fillList([old(:);find(ismember(paths(:),files))])
    end
    function fillList(selected)
        tab=cell(numel(paths),5);
        for i=1:numel(paths)
            f=dir(paths{i});
            try
                run=load(paths{i},'sMP');mode=evRouteMode(run.sMP);
            catch
                mode='Unavailable';
            end
            tab(i,:)={ismember(i,selected),f.name,mode,round(f.bytes/1e6,1),f.folder};
        end
        list.Data=tab;baseline.ItemsData=[];baseline.Items=tab(:,2)';
        if ~isempty(paths)
            baseline.ItemsData=1:numel(paths);baseline.Value=selected(1);
        end
        status.Text=sprintf('%d simulations available. Select the runs to include.',numel(paths));
        readSignals([],[])
    end
    function setBase(~,~)
        list.Data{baseline.Value,1}=true;
        readSignals([],[])
    end
    function changed(~,~)
        selected=find(cell2mat(list.Data(:,1)));
        if ~isempty(selected)&&~ismember(baseline.Value,selected)
            baseline.Value=selected(1);readSignals([],[])
        end
        status.Text=sprintf('%d simulations selected.',numel(selected));
    end
    function pickFolder(~,~)
        folder=uigetdir(output);
        if ischar(folder),output=folder;displayFolder.Value=output;end
    end
    function generate(~,~)
        progress=uiprogressdlg(fig,'Title','Vehicle analysis','Message','Loading inputs and checking physical balances...','Indeterminate','on');
        cleanup=onCleanup(@()close(progress));
        try
            selected=find(cell2mat(list.Data(:,1)));
            assert(~isempty(selected),'Select at least one result.')
            selected=[baseline.Value;setdiff(selected(:),baseline.Value,'stable')];
            cfg=c;
            cfg.targets=struct();
            for i=1:size(tdata,1)
                value=strtrim(string(values.Data{i,3}));x=str2double(value);
                if i<=numel(targetNames)
                    assert(value=="" || (isreal(x)&&isfinite(x)),'Invalid target in row %d.',i)
                    if ~isequaln(x,str2double(targetText(c.targets.(targetNames{i}))))
                        cfg.targets.(targetNames{i})=x;
                    end
                else
                    assert(isreal(x)&&isfinite(x)&&x>=0,'Invalid setting in row %d.',i)
                    cfg.(extra{i-numel(targetNames)})=x;
                end
            end
            include=[{'Overview'} ids([checks.Value])];
            drawnow
            [file,finished]=evBusReport(paths(selected),output,cfg,include);
            status.Text=sprintf('Generated %d of %d runs. %s',numel(finished),numel(selected),file);
            status.Tooltip=file;
            if auto.Value,web(file,'-browser');end
        catch err
            status.Text=err.message;
            clear cleanup
            uialert(fig,err.message,'Cannot generate report')
        end
    end
end
