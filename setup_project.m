function cfg = setup_project()
%SETUP_PROJECT Add the MATLAB modules to the path and return the shared settings.
projectRoot = fileparts(mfilename('fullpath'));
addpath(genpath(fullfile(projectRoot, 'src')));
cfg = project_config();
end
