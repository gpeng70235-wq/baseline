function outputs = run_algorithm_suite(controller, display_name, output_root)
%RUN_ALGORITHM_SUITE Generate one controller's final data and paper figures.
initialize_paths();
motor = motor_params();
inverter = inverter_params();
control = control_params();
sim = simulation_params();
sim.results_root = fullfile(output_root, 'data');
cases = test_cases();
case_names = {'nominal_steady_state', 'speed_step', 'load_torque_step'};
summary_rows = cell(numel(case_names), 9);
outputs = struct();

for case_index = 1:numel(case_names)
    case_cfg = select_case(cases, case_names{case_index});
    case_control = control_for_case(control, case_cfg, motor);
    fprintf('Running clean suite %s / %s...\n', display_name, case_cfg.name);
    result = simulate_case(case_cfg, controller, motor, inverter, ...
        case_control, sim);
    validate_full_simulation(result);
    metrics = calculate_metrics(result);
    write_case_data(result, output_root);
    save_case_figure(result, display_name, output_root);
    speed_pp = peak_to_peak(result.logs.speed_rpm( ...
        result.logs.t >= 0.5 * result.logs.t(end)));
    summary_rows(case_index, :) = {case_cfg.name, ...
        metrics.current_rmse_A, metrics.phase_current_thd_percent, ...
        metrics.torque_ripple_peak_to_peak_Nm, speed_pp, ...
        metrics.paper_equivalent_switching_frequency_Hz, ...
        metrics.average_leg_switching_frequency_Hz, ...
        metrics.mean_total_eval_count, metrics.mean_controller_time_s};
    outputs.cases.(case_cfg.name).result = result;
    outputs.cases.(case_cfg.name).metrics = metrics;
end

outputs.summary = cell2table(summary_rows, 'VariableNames', { ...
    'case_name', 'current_rmse_A', 'phase_current_thd_percent', ...
    'torque_ripple_pp_Nm', 'speed_pp_rpm', ...
    'paper_switching_frequency_Hz', 'average_leg_switching_frequency_Hz', ...
    'mean_eval_count', 'mean_controller_time_s'});
writetable(outputs.summary, fullfile(output_root, 'data', ...
    'summary_metrics.csv'));

profiles = paper_section_profiles();
[outputs.current_step.metrics, traces] = measure_fig23_current_step( ...
    profiles.fig23.motor, profiles.fig23.inverter, ...
    profiles.fig23.control, profiles.fig23.sim, false, {controller}, ...
    profiles.fig23.test_speed_rpm, profiles.fig23.test_window);
outputs.current_step.trace = traces{1};
writetable(outputs.current_step.metrics, fullfile(output_root, 'data', ...
    'current_step_metrics.csv'));
write_current_step_data(traces{1}, output_root);
save_current_step_figure(traces{1}, profiles.fig23.measurement_cutoff_Hz, ...
    display_name, output_root);

outputs.robustness = run_controller_robustness(controller, display_name, ...
    output_root, profiles.tableiii);
save_switching_figure(outputs.cases.nominal_steady_state.result, ...
    display_name, output_root);
end

function case_cfg = select_case(cases, name)
index = find(strcmpi({cases.name}, name), 1);
if isempty(index)
    error('run_algorithm_suite:MissingCase', 'Unknown case %s.', name);
end
case_cfg = cases(index);
end

function write_case_data(result, output_root)
logs = result.logs;
table_out = table(logs.t, logs.speed_rpm, logs.omega_ref_rpm, ...
    logs.id, logs.id_ref, logs.iq, logs.iq_ref, logs.torque_e, ...
    logs.load_torque, logs.ia, logs.ib, logs.ic, ...
    logs.switch_transition, logs.total_eval_count, ...
    'VariableNames', {'time_s', 'speed_rpm', 'speed_ref_rpm', ...
    'id_A', 'id_ref_A', 'iq_A', 'iq_ref_A', 'torque_Nm', ...
    'load_torque_Nm', 'ia_A', 'ib_A', 'ic_A', ...
    'switch_transition', 'eval_count'});
writetable(table_out, fullfile(output_root, 'data', ...
    [result.case.name '_timeseries.csv']));
end

function save_case_figure(result, display_name, output_root)
logs = result.logs;
fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1050 760]);
tiledlayout(fig, 4, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; plot(logs.t, logs.speed_rpm, 'LineWidth', 1.0); hold on;
plot(logs.t, logs.omega_ref_rpm, '--', 'LineWidth', 1.0); grid on;
ylabel('Speed [rpm]'); legend('speed', 'reference', 'Location', 'best');
title([display_name ' - ' strrep(result.case.name, '_', ' ')]);
nexttile; plot(logs.t, logs.id, 'LineWidth', 0.8); hold on;
plot(logs.t, logs.id_ref, '--'); grid on; ylabel('i_d [A]');
legend('i_d', 'i_d^*', 'Location', 'best');
nexttile; plot(logs.t, logs.iq, 'LineWidth', 0.8); hold on;
plot(logs.t, logs.iq_ref, '--'); grid on; ylabel('i_q [A]');
legend('i_q', 'i_q^*', 'Location', 'best');
nexttile; plot(logs.t, logs.torque_e, 'LineWidth', 0.8); hold on;
plot(logs.t, logs.load_torque, '--'); grid on;
ylabel('Torque [N m]'); xlabel('Time [s]');
legend('T_e', 'T_L', 'Location', 'best');
name = case_figure_name(result.case.name);
save_figure_pair(fig, output_root, name);
close(fig);
end

function name = case_figure_name(case_name)
switch case_name
    case 'nominal_steady_state'
        name = 'paper_Fig16_steady_state';
    case 'speed_step'
        name = 'paper_Fig21_speed_step';
    case 'load_torque_step'
        name = 'paper_Fig22_load_torque_step';
    otherwise
        name = case_name;
end
end

function write_current_step_data(trace, output_root)
table_out = table(trace.plant_t, trace.plant_iq, ...
    repmat(trace.final_iq_ref, numel(trace.plant_t), 1), ...
    'VariableNames', {'time_s', 'iq_A', 'final_iq_reference_A'});
writetable(table_out, fullfile(output_root, 'data', ...
    'current_step_timeseries.csv'));
end

function save_current_step_figure(trace, cutoff_Hz, display_name, output_root)
iq_scope = lowpass_trace(trace.plant_iq, trace.plant_t, cutoff_Hz);
reference = zeros(size(trace.plant_t));
reference(trace.plant_t >= trace.step_time) = trace.final_iq_ref;
fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 920 480]);
plot(trace.plant_t, iq_scope, 'LineWidth', 1.2); hold on;
plot(trace.plant_t, reference, '--', 'LineWidth', 1.1); grid on;
xlim([trace.step_time - 0.01, trace.step_time + 0.03]);
xlabel('Time [s]'); ylabel('i_q [A]');
legend(display_name, 'i_q^*', 'Location', 'southeast');
title([display_name ' - paper Fig. 23 current step']);
save_figure_pair(fig, output_root, 'paper_Fig23_current_step');
close(fig);
end

function save_switching_figure(result, display_name, output_root)
logs = result.logs;
fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 980 600]);
tiledlayout(fig, 2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
nexttile; stairs(logs.t, cumsum(logs.switch_transition), 'LineWidth', 1.0);
grid on; ylabel('Cumulative transitions');
title([display_name ' - paper Figs. 14-15 switching behavior']);
nexttile; plot(logs.t, logs.total_eval_count, 'LineWidth', 1.0);
grid on; ylabel('Cost evaluations'); xlabel('Time [s]');
save_figure_pair(fig, output_root, 'paper_Fig14_15_switching_and_burden');
close(fig);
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
