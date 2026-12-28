function [targets,changes]=evTargets(path,overrides)
% Workbook values use the same units as the reported indicators.
if nargin<2,overrides=struct();end
keys={'consumption','rmse','temperature','capture','currentUtil','efficiency','jerk','shiftsPerKm'};
units={'kWh/100 km','km/h','°C','%','%','%','m/s³','shifts/km'};
assert(isfile(path),'Missing engineering targets workbook %s',path)
data=readcell(path,'Sheet','Targets','Range','B7:F14','UseExcel',false);
changes={};targets=struct;
for j=1:numel(keys)
    key=keys{j};i=find(strcmp(data(:,1),key));
    assert(isscalar(i),'Targets must contain exactly one row for %s.',key)
    rule='Max';if ismember(j,[4 6]),rule='Min';end
    assert(strcmp(data{i,3},rule)&&strcmp(data{i,5},units{j}),'Check rule and unit for %s. Expected %s in %s.',key,rule,units{j})
    x=data{i,4};
    if isa(x,'missing')||isempty(x),x=NaN;end
    check(x,key,units{j},sprintf('Targets!E%d',i+6))
    if isfield(overrides,key)
        value=overrides.(key);
        if isempty(value),value=NaN;end
        check(value,key,units{j},'Report override')
        if ~isequaln(x,value),changes{end+1}=key;end %#ok<AGROW>
        x=value;
    end
    targets.(key)=x;
end
end

function check(x,key,unit,source)
assert(isnumeric(x)&&isscalar(x)&&isreal(x)&&(isnan(x)|| ...
    (isfinite(x)&&(x>=0||strcmp(key,'temperature'))&&(~strcmp(unit,'%')||x<=100))), ...
    '%s for %s must be a number in %s or blank. Enter percentages from 0 to 100.',source,key,unit)
end
