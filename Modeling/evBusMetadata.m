function [sMP,mask]=evBusMetadata(data)
% Excel C:D. Retain literal configuration values without evaluating text.
keys={'sMP.cfg.nameshort','sMP.ctrl.cpc.dataset.prg','sMP.ctrl.cpc.fileCDS', ...
    'sMP.ctrl.cpc.filePar','sMP.ctrl.cpc.version','sMP.ctrl.cpc.EEP.enm_p_Conf.EgyMdAv_u8', ...
    'sMP.phys.mec.mec_axleConfig'};
sMP=struct;
mask=false(size(data,1),1);
for j=1:numel(keys)
    key=keys{j};
    row=find(strcmp(data(:,1),key));
    assert(isscalar(row),'Missing or duplicate configuration field %s.',key)
    mask(row)=true;
    value=data{row,2};
    if strcmp(key,'sMP.phys.mec.mec_axleConfig')
        value=evBusNumeric(value,key);
        validateattributes(value,{'numeric'},{'size',[1 2],'integer','positive'},'Configuration',key)
    elseif isa(value,'missing')
        value='';
    end
    parts=strsplit(extractAfter(key,'sMP.'),'.');
    sMP=setfield(sMP,parts{:},value);
end
end
