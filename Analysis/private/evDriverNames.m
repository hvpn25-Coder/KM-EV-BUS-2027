function L=evDriverNames(L)
% Saved runs before the workbook capitalization change use lowercase p.
for field={'drv_AccPdl_pos','drv_BrkPdl_pos'}
    key=field{1};old=strrep(key,'Pdl','pdl');
    if ~isfield(L,key) && isfield(L,old),L.(key)=L.(old);end
end
end
