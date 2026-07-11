function outputs = run_controller_robustness(controller, display_name, output_root, profile)
%RUN_CONTROLLER_ROBUSTNESS Generate Figs. 17-19 under common conditions.
parameters = {'Rs', 'Ls', 'psi_f'};
scales = [0.5 1.0 1.5];
rows = cell(numel(parameters) * numel(scales), 8);
row_index = 0;
outputs = struct();

for parameter_index = 1:numel(parameters)
    parameter = parameters{parameter_index};
    result = run_schedule(controller, profile, parameter);
    logs = result.logs;
    speed_scope = lowpass_trace(logs.speed_rpm, logs.t, ...
        profile.speed_cutoff_Hz);
    id_scope = lowpass_trace(logs.id, logs.t, profile.id_cutoff_Hz);
    iq_scope = lowpass_trace(logs.iq, logs.t, profile.iq_cutoff_Hz);
    save_robustness_data(logs, speed_scope, id_scope, iq_scope, ...
        parameter, output_root);
    save_robustness_figure(logs, speed_scope, id_scope, iq_scope, ...
        parameter, display_name, output_root);

    starts = profile.schedule.times(2:4);
    for scale_index = 1:numel(scales)
        row_index = row_index + 1;
        t_start = starts(scale_index) + profile.window_offset_s;
        t_end = t_start + profile.window_length_s;
        mask = logs.t >= t_start & logs.t < t_end;
        rows(row_index, :) = {parameter, scales(scale_index), ...
            peak_to_peak(speed_scope(mask)), peak_to_peak(id_scope(mask)), ...
            peak_to_peak(iq_scope(mask)), ...
            mean(logs.total_eval_count(mask), 'omitnan'), t_start, t_end};
    end
    outputs.(parameter).result = result;
end

outputs.metrics = cell2table(rows, 'VariableNames', { ...
    'parameter', 'scale', 'speed_pp_rpm', 'id_pp_A', 'iq_pp_A', ...
    'mean_eval_count', 'window_start_s', 'window_end_s'});
writetable(outputs.metrics, fullfile(output_root, 'data', ...
    'parameter_robustness_metrics.csv'));
end

function result = run_schedule(controller, profile, parameter)
motor = profile.motor;
sim = profile.sim;
case_cfg.name = ['robustness_' parameter];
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
result = simulate_case(case_cfg, controller, motor, profile.inverter, ...
    control_for_case(profile.control, case_cfg, motor), sim);
validate_full_simulation(result);
end

function save_robustness_data(logs, speed, id, iq, parameter, output_root)
table_out = table(logs.t, speed, id, iq, logs.iq_ref, ...
    'VariableNames', {'time_s', 'speed_rpm', 'id_A', 'iq_A', 'iq_ref_A'});
writetable(table_out, fullfile(output_root, 'data', ...
    ['paper_Fig_robustness_' parameter '.csv']));
end

function save_robustness_figure(logs, speed, id, iq, parameter, display_name, output_root)
figure_number = parameter_figure_number(parameter);
fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1040 650]);
tiledlayout(fig, 3, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; plot(logs.t, speed, 'LineWidth', 1.0); grid on;
ylabel('Speed [rpm]'); title([display_name ' - paper Fig. ' ...
    num2str(figure_number) ' ' parameter ' robustness']);
nexttile; plot(logs.t, id, 'LineWidth', 0.9); grid on; ylabel('i_d [A]');
nexttile; plot(logs.t, iq, 'LineWidth', 0.9); hold on;
plot(logs.t, logs.iq_ref, '--'); grid on; ylabel('i_q [A]');
xlabel('Time [s]');
for axis_handle = findall(fig, 'Type', 'axes')'
    xline(axis_handle, 1, ':', 'HandleVisibility', 'off');
    xline(axis_handle, 2, ':', 'HandleVisibility', 'off');
    xline(axis_handle, 3, ':', 'HandleVisibility', 'off');
end
last_axis = findall(fig, 'Type', 'axes');
legend(last_axis(1), 'i_q', 'i_q^*', 'Location', 'best');
save_figure_pair(fig, output_root, ...
    ['paper_Fig' num2str(figure_number) '_robustness_' parameter]);
close(fig);
end

function number = parameter_figure_number(parameter)
switch parameter
    case 'Rs'
        number = 17;
    case 'Ls'
        number = 18;
    otherwise
        number = 19;
end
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
