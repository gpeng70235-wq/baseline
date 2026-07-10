function sim = simulation_params()
%SIMULATION_PARAMS Sampling and result-storage parameters.
project_root = fileparts(fileparts(mfilename('fullpath')));

sim.Ts_control = 1e-4;
sim.Ts_simulation = 1e-5;
sim.duration_tolerance = 1e-10;
sim.steady_state_fraction = 0.5;
sim.max_current_abs = 150;
sim.max_speed_abs_rpm = 6000;
sim.max_torque_abs = 80;
sim.dual_application_mode = 'piecewise';
sim.dual_sequence_mode = 'v1_split';
sim.previous_dual_voltage_mode = 'last_vector';

sim.project_root = project_root;
sim.results_root = fullfile(project_root, 'results');
end
