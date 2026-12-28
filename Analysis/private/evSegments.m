function [first,last,seconds] = evSegments(t,mask,minSeconds)
% Treat samples as states until the following time stamp.
edges = diff([false;mask(:);false]);
first=find(edges==1);last=find(edges==-1)-1;
seconds=t(min(last+1,numel(t)))-t(first);
keep=seconds>=minSeconds;
first=first(keep);last=last(keep);seconds=seconds(keep);
end
