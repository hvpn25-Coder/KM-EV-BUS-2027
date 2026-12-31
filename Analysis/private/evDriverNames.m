function L=evDriverNames(L)
% Normalize historical pedal names for analysis.
for field={'drv_AccPdl_pos','drv_BrkPdl_pos'}
    key=field{1};old=strrep(key,'Pdl','pdl');
    if ~isfield(L,key) && isfield(L,old),L.(key)=L.(old);end
end
if ~isfield(L,'BrkPdlPosn_Cval')
    if isfield(L,'drv_BrkPdlPosn_Cval')
        L.BrkPdlPosn_Cval=L.drv_BrkPdlPosn_Cval;
    elseif isfield(L,'drv_BrkPdl_pos')
        L.BrkPdlPosn_Cval=L.drv_BrkPdl_pos;
    end
end
end
