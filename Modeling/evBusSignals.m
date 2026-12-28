function [names,aliases] = evBusSignals()
% A comma in a Signals cell separates equivalent logout fields.
file = fullfile(fileparts(mfilename('fullpath')),'EV_Bus_2027_Model_Info.xlsx');
raw = readcell(file,'Sheet','Signals','Range','C3:C500');
names = strings(0,1);
aliases = cell(0,2);
for i = 1:numel(raw)
    if ~ischar(raw{i}), continue, end
    entry = strtrim(raw{i});
    if ~startsWith(entry,{'logout.','(logout.'}), continue, end
    parts = strtrim(strsplit(entry,',','CollapseDelimiters',false));
    names = [names; string(parts(:))]; %#ok<AGROW>
    if isscalar(parts), continue, end
    fields = extractAfter(string(parts),'logout.');
    assert(all(startsWith(parts,'logout.')) && all(cellfun(@isvarname,cellstr(fields))), ...
        'Use plain logout field names for aliases in Signals!C%d.',i+2)
    for j = 2:numel(parts)
        aliases(end+1,:) = {char(fields(1)),char(fields(j))}; %#ok<AGROW>
    end
end
end
