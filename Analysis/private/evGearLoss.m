function kw=evGearLoss(P,rpm,torque,gear)
% Reproduce clipping and interpolation at the combined gearbox input.
if ~isfield(P.phys.hvs,'gbx'),kw=zeros(size(torque));return,end
g=P.phys.hvs.gbx;
r=P.phys.hvs.drvEmot.emot_nTab_1stD;
q=g.inputTorque_Nm;
kw=interpn(r,q,g.gearNumber,g.powerLoss_kW,min(max(rpm,0),r(end)), ...
    min(max(torque,q(1)),q(end)),min(max(gear,1),numel(g.gearNumber)),'linear');
end
