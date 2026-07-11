function profiles = paper_section_profiles()
%PAPER_SECTION_PROFILES Explicit Section IV simulation and V experiment fits.
profiles.experiment.motor = motor_params();
profiles.experiment.inverter = inverter_params();
profiles.experiment.control = control_params();
profiles.experiment.sim = simulation_params();

profiles.simulation = profiles.experiment;
profiles.simulation.motor.torque_constant_mode = 'electromagnetic';
profiles.simulation.inverter.Vdc = 260;
profiles.simulation.control.speed_kp = 0.85;
profiles.simulation.control.speed_ki = 12;

% Fig. 23 omits speed, dc-link voltage, and measurement bandwidth. This
% common C/P profile is identified in Iter26 from the paper's 0-1 s trace.
profiles.fig23 = profiles.experiment;
profiles.fig23.inverter.Vdc = 100;
profiles.fig23.test_speed_rpm = 1000;
profiles.fig23.measurement_cutoff_Hz = 125;
profiles.fig23.test_window.step_time = 0.5;
profiles.fig23.test_window.t_end = 1.0;
profiles.fig23.transient_metric = 'current_rise_time_10_90_ms';

% Figs. 17-19 and Table III use one online parameter schedule. The dc link
% and exported-channel bandwidths are omitted by the paper and identified
% globally in Iter33; controller feedback remains unfiltered.
profiles.tableiii = profiles.experiment;
profiles.tableiii.inverter.Vdc = 270;
profiles.tableiii.test_speed_rpm = 3000;
profiles.tableiii.load_torque_Nm = 8;
profiles.tableiii.speed_cutoff_Hz = 300;
profiles.tableiii.id_cutoff_Hz = 20;
profiles.tableiii.iq_cutoff_Hz = 50;
profiles.tableiii.window_offset_s = 0.03;
profiles.tableiii.window_length_s = 0.10;
profiles.tableiii.schedule.times = [0 1 2 3];
profiles.tableiii.schedule.scales = [1 0.5 1 1.5];
end
