function [file,runs]=evBusReport(inputs,outDir,c,sections)
% EVBUSREPORT Generate a portable vehicle report. First file is the baseline.
root=fileparts(mfilename('fullpath')); modelDir=fullfile(fileparts(root),'Modeling');
if nargin<2||isempty(outDir),outDir=fullfile(root,'Results');end
if nargin<3||isempty(c),c=jsondecode(fileread(fullfile(root,'Config','analysis.json')));end
if nargin<4,sections={};end
% jsondecode converts null fields to empty arrays. Restore JSON null on export.
for field=fieldnames(c.targets)'
    if isempty(c.targets.(field{1})),c.targets.(field{1})=NaN;end
end
inputs=cellstr(string(inputs));
assert(~isempty(inputs),'Select at least one simulation.')
assert(c.socFloor>=0&&c.socCeiling<=100&&c.socFloor<c.socCeiling && c.segmentKm>0 && c.nearLimit>0 && c.nearLimit<=1 && c.lossPercentile>0 && c.lossPercentile<=100 && c.eventWindowSeconds>0,'Check SOC, interval and diagnostic settings.')
runs=cell(1,numel(inputs));errors={};base=[];
for j=1:numel(inputs)
    try
        [~,name,ext]=fileparts(inputs{j});
        assert(isfile(inputs{j}),'File not found.')
        vars=who('-file',inputs{j});
        assert(all(ismember({'logout','sMP'},vars)),'File must contain logout and sMP.')
        x=load(inputs{j},'logout','sMP');
        result=evAnalyze(x.logout,x.sMP,c,modelDir);
        if j==1,base=x.sMP.route;end
        result.sameRoute=isequaln(x.sMP.route,base);
        result.file=[name ext];runs{j}=result;
        clear x result
    catch err
        if j==1
            throwAsCaller(addCause(MException('EVBus:InvalidReference','Cannot analyze %s. %s',inputs{j},err.message),err))
        end
        errors{end+1}=[name ext ' - ' err.message]; %#ok<AGROW>
    end
end
runs=runs(~cellfun(@isempty,runs));
if ~isfolder(outDir),mkdir(outDir);end
stamp=char(datetime('now','Format','yyyyMMdd_HHmmss_SSS'));
file=fullfile(outDir,['EVBus_' stamp '.html']);
data=struct('runs',{runs},'errors',{errors},'config',c,'sections',{cellstr(string(sections))}, ...
    'generated',char(datetime('now','Format','dd MMM yyyy HH:mm')),'version','1.0','matlab',version('-release'));
lines=readlines(fullfile(root,'Config','methods.txt'),'EmptyLineRule','skip','Encoding','UTF-8');
data.methods=cellfun(@(x)strsplit(x,'|'),cellstr(lines),'UniformOutput',false);
data.units=fileread(fullfile(root,'Config','units.json'));
workbook=fullfile(modelDir,'EV_Bus_2027_Model_Info.xlsx');
data.dictionary={};data.definitions={};
if isfile(workbook)
    try
        data.dictionary=readcell(workbook,'Sheet','Signals','Range','B1:F200');
        for sheet=["sMP Parameters","Other Parameters"]
            tmp=readcell(workbook,'Sheet',sheet,'Range','B6:F150');
            data.definitions=[data.definitions;tmp(:,[1 2 4 5])];
        end
        for item={'definitions','dictionary'}
            tmp=data.(item{1});tmp(~cellfun(@ischar,tmp))={''};data.(item{1})=tmp(~cellfun(@isempty,tmp(:,2)),:);
        end
    catch
        data.dictionary={};data.definitions={};
    end
end
template=fileread(fullfile(root,'Templates','report.html'));
template=strrep(template,'/*STYLE*/',fileread(fullfile(root,'Templates','style.css')));
template=strrep(template,'/*SCRIPT*/',fileread(fullfile(root,'Templates','app.js')));
html=strrep(template,'/*DATA*/',strrep(jsonencode(data),'<','\u003c'));
[fid,msg]=fopen(file,'w','n','UTF-8');assert(fid>=0,'%s',msg)
clean=onCleanup(@()fclose(fid));
fprintf(fid,'%s',html);
end
