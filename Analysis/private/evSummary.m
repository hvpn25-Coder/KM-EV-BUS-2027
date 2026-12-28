function s=evSummary(t,p)
% Gross import and export, splitting linear intervals at zero crossings.
a=p(1:end-1);b=p(2:end);dt=diff(t)/3600;
flip=a.*b<0;
correction=sum(dt(flip).*abs(a(flip).*b(flip))./(2*abs(a(flip)-b(flip))));
s.net=trapz(t,p)/3600;
s.draw=trapz(t,max(0,p))/3600-correction;
s.returned=trapz(t,max(0,-p))/3600-correction;
end
