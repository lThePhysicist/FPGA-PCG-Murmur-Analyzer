function startup_pcg()
%STARTUP_PCG  Add the project paths. Called at the top of every script.
r = fileparts(mfilename('fullpath'));
addpath(fullfile(r, 'config'), fullfile(r, 'scripts'), ...
        genpath(fullfile(r, 'lib')));
end
