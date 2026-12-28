function [names,aliases,scales] = evBusSignals()
% Names and units are paired by position. A single unit applies to all names.
file = fullfile(fileparts(mfilename('fullpath')),'EV_Bus_2027_Model_Info.xlsx');
raw = readcell(file,'Sheet','Signals','Range','C3:D500');
names = strings(0,1);
aliases = cell(0,2);
scales = zeros(0,1);
for i = 1:size(raw,1)
    if ~ischar(raw{i,1}), continue, end
    entry = strtrim(raw{i,1});
    if ~startsWith(entry,{'logout.','(logout.'}), continue, end
    parts = strtrim(strsplit(entry,',','CollapseDelimiters',false));
    names = [names; string(parts(:))]; %#ok<AGROW>
    if isscalar(parts), continue, end
    assert(ischar(raw{i,2}),'Missing alias units in Signals!D%d.',i+2)
    units = strtrim(split(string(raw{i,2}),','));
    if isscalar(units),units=repmat(units,numel(parts),1);end
    assert(numel(units)==numel(parts) && all(strlength(units)>0), ...
        'Match each alias to its unit in Signals!D%d.',i+2)
    fields = extractAfter(string(parts),'logout.');
    assert(all(startsWith(parts,'logout.')) && all(cellfun(@isvarname,cellstr(fields))), ...
        'Use plain logout field names for aliases in Signals!C%d.',i+2)
    for j = 2:numel(parts)
        aliases(end+1,:) = {char(fields(1)),char(fields(j))}; %#ok<AGROW>
        if units(1)==units(j)
            scale=1;
        else
            switch units(1)+" -> "+units(j)
                case {"RPM -> rad per sec","RPM -> rad/s"}, scale=pi/30;
                case "kW -> W", scale=1000;
                case "W -> kW", scale=0.001;
                otherwise
                    error('Unsupported conversion %s to %s in Signals!D%d.',units(1),units(j),i+2)
            end
        end
        scales(end+1,1)=scale; %#ok<AGROW>
    end
end
end
