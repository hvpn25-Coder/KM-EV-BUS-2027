function L=evDriverNames(L)
% Normalize both historical brake pedal spellings for analysis.
for field={'drv_AccPdl_pos','drv_BrkPdl_pos'}
    key=field{1};old=strrep(key,'Pdl','pdl');
    if ~isfield(L,key) && isfield(L,old),L.(key)=L.(old);end
end
if ~isfield(L,'drv_BrkPdlPosn_Cval') && isfield(L,'drv_BrkPdl_pos')
    L.drv_BrkPdlPosn_Cval=L.drv_BrkPdl_pos;
end
end
