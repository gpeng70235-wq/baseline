function table_out = measure_tableiii_paper_profile(profile, write_output)
%MEASURE_TABLEIII_PAPER_PROFILE Reproduce Figs. 17-19 and Table III.
initialize_paths();
if nargin < 1 || isempty(profile)
    profiles = paper_section_profiles();
    profile = profiles.tableiii;
end
if nargin < 2 || isempty(write_output), write_output = true; end

parameters = {'Rs', 'Ls', 'psi_f'};
scales = [0.5 1.0 1.5];
paper.speed = [26 25 25; 28 26 25; 25 25 30];
paper.id = [0.92 0.96 0.98; 1.18 0.70 0.73; 0.85 0.86 1.17];
paper.iq = [0.87 0.80 0.91; 1.08 1.05 0.72; 0.95 0.92 1.52];
segment_starts = profile.schedule.times(2:4);
rows = cell(numel(parameters) * numel(scales), 17);
row_index = 0;

for parameter_index = 1:numel(parameters)
    fprintf('Running Table III paper profile %s / wu2025...\n', ...
        parameters{parameter_index});
    result = run_schedule(profile, parameters{parameter_index});
    logs = result.logs;
    speed_scope = lowpass_trace(logs.speed_rpm, logs.t, ...
        profile.speed_cutoff_Hz);
    id_scope = lowpass_trace(logs.id, logs.t, profile.id_cutoff_Hz);
    iq_scope = lowpass_trace(logs.iq, logs.t, profile.iq_cutoff_Hz);

    for scale_index = 1:numel(scales)
        row_index = row_index + 1;
        t_start = segment_starts(scale_index) + profile.window_offset_s;
        t_end = t_start + profile.window_length_s;
        mask = logs.t >= t_start & logs.t < t_end;
        target = [paper.speed(parameter_index, scale_index), ...
            paper.id(parameter_index, scale_index), ...
            paper.iq(parameter_index, scale_index)];
        rows(row_index, :) = measure_row(parameters{parameter_index}, ...
            scales(scale_index), target, result, mask, speed_scope, ...
            id_scope, iq_scope);
    end
end

table_out = cell2table(rows, 'VariableNames', { ...
    'parameter', 'scale', 'controller', 'paper_speed_pp_rpm', ...
    'current_speed_pp_rpm', 'paper_id_pp_A', 'current_id_scope_pp_A', ...
    'paper_iq_pp_A', 'current_iq_scope_pp_A', 'current_id_raw_pp_A', ...
    'current_iq_raw_pp_A', 'phase_current_thd_percent', ...
    'torque_raw_pp_Nm', 'paper_switching_frequency_Hz', ...
    'mean_eval_count', 'tableiii_score', 'failed'});

if write_output
    out_dir = fullfile(profile.sim.results_root, 'paper_gate');
    if ~exist(out_dir, 'dir'), mkdir(out_dir); end
    writetable(table_out, fullfile(out_dir, ...
        'tableiii_paper_profile_metrics.csv'));
    disp(table_out);
end
end

function result = run_schedule(profile, parameter)
motor = profile.motor;
sim = profile.sim;
sim.plant_motor_override = motor;
case_cfg.name = ['tableiii_online_' parameter];
case_cfg.t_end = profile.schedule.times(end) + 1;
case_cfg.id_ref = 0;
case_cfg.initial_speed_rpm = profile.test_speed_rpm;
case_cfg.initial_id = 0;
case_cfg.initial_iq = torque_to_iq(profile.load_torque_Nm, motor);
case_cfg.speed_profile.initial_rpm = profile.test_speed_rpm;
case_cfg.speed_profile.final_rpm = profile.test_speed_rpm;
case_cfg.speed_profile.step_time = inf;
case_cfg.load_profile.initial_torque = profile.load_torque_Nm;
case_cfg.load_profile.final_torque = profile.load_torque_Nm;
case_cfg.load_profile.step_time = inf;
case_cfg.controller_parameter_schedule.parameter = parameter;
case_cfg.controller_parameter_schedule.times = profile.schedule.times;
case_cfg.controller_parameter_schedule.scales = profile.schedule.scales;
result = simulate_case(case_cfg, 'wu2025', motor, profile.inverter, ...
    control_for_case(profile.control, case_cfg, motor), sim);
validate_full_simulation(result);
end

function row = measure_row(parameter, scale, target, result, mask, speed_scope, id_scope, iq_scope)
logs = result.logs;
speed_pp = peak_to_peak(speed_scope(mask));
id_pp = peak_to_peak(id_scope(mask));
iq_pp = peak_to_peak(iq_scope(mask));
id_raw_pp = peak_to_peak(logs.id(mask));
iq_raw_pp = peak_to_peak(logs.iq(mask));
torque_pp = peak_to_peak(logs.torque_e(mask));
fundamental_hz = abs(mean(logs.omega_m(mask))) * ...
    result.plant_motor.pole_pairs / (2 * pi);
[thd, ~] = calculate_thd(logs.ia(mask), result.sim.Ts_control, ...
    fundamental_hz);
sw = calculate_switching_frequency(logs.t(mask), ...
    logs.switch_transition(mask));
score = abs(speed_pp - target(1)) / 15 + ...
    abs(id_pp - target(2)) / 0.5 + abs(iq_pp - target(3)) / 0.5;
row = {parameter, scale, 'wu2025', target(1), speed_pp, target(2), ...
    id_pp, target(3), iq_pp, id_raw_pp, iq_raw_pp, thd, torque_pp, ...
    sw.paper_equivalent_switching_frequency_Hz, ...
    mean(logs.total_eval_count(mask), 'omitnan'), score, ''};
end

function y = lowpass_trace(x, t, cutoff_Hz)
y = x;
tau = 1 / (2 * pi * cutoff_Hz);
for index = 2:numel(x)
    dt = t(index) - t(index - 1);
    alpha = dt / (tau + dt);
    y(index) = y(index - 1) + alpha * (x(index) - y(index - 1));
end
end

function value = peak_to_peak(x)
x = x(isfinite(x));
value = max(x) - min(x);
end
