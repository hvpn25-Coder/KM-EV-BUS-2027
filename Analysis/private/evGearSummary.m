function G=evGearSummary(L,P)
% Trapezoidal sample weights allocate each transition consistently across gears.
t=L.sec(:);dt=diff(t);w=([0;dt]+[dt;0])/2;
gear=L.hvs_zfCetrax_gbx_gearAct(:);
rpm=L.hvs_EMD1_ACT_Motorspeed(:);
tq=L.hvs_EMD1_ACT_Torque_Nm(:)+L.hvs_EMD2_ACT_Torque_Nm(:);
if isfield(L,'hvs_zfCetrax_gbx_pwrLoss_info')
    loss=L.hvs_zfCetrax_gbx_pwrLoss_info(:);
elseif isfield(L,'hvs_zfCetrax_gbx_PwrLoss_info')
    loss=L.hvs_zfCetrax_gbx_PwrLoss_info(:);
else
    loss=zeros(size(t));
end
G.mapped=isfield(P.phys.hvs,'gbx');
G.mapError=NaN;
if G.mapped
    G.mapError=max(abs(loss-evGearLoss(P,rpm,tq,gear)));
end
G.byGear=zeros(3,8);
for j=1:3
    use=gear==j;
    energy=@(x)sum(w(use).*x(use))/3600;
    G.byGear(j,:)=[j,sum(w(use))/60,energy(loss.*(tq>=0)),energy(loss.*(tq<0)), ...
        energy(loss),max([0;loss(use)]),max([0;abs(tq(use))]),max([0;rpm(use)])];
end
end
