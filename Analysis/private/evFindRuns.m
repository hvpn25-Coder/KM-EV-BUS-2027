function paths=evFindRuns(simDir)
% Newest first. Include files saved before the Results directory was introduced.
files=[dir(fullfile(simDir,'Results','*.mat'));dir(fullfile(simDir,'*.mat'))];
[~,order]=sort([files.datenum],'descend');
files=files(order);
paths=fullfile({files.folder},{files.name});
end
