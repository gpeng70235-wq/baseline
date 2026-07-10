function project_root = initialize_paths()
%INITIALIZE_PATHS Add this independent project to the MATLAB path.
project_root = fileparts(mfilename('fullpath'));
addpath(project_root);
addpath(genpath(fullfile(project_root, 'config')));
addpath(genpath(fullfile(project_root, 'common')));
addpath(genpath(fullfile(project_root, 'plant')));
addpath(genpath(fullfile(project_root, 'controllers')));
addpath(genpath(fullfile(project_root, 'analysis')));
addpath(genpath(fullfile(project_root, 'validation')));
addpath(genpath(fullfile(project_root, 'plots')));
addpath(genpath(fullfile(project_root, 'diagnostics')));
end
