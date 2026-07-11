function outputs = run_single_case(case_name, controller_name)
%RUN_SINGLE_CASE Run one configured case.
if nargin < 1 || isempty(case_name)
    case_name = 'nominal_steady_state';
end
if nargin < 2 || isempty(controller_name)
    controller_name = 'both';
end

initialize_paths();
motor = motor_params();
inverter = inverter_params();
sim = simulation_params();
control = control_params();
cases = test_cases();
case_cfg = select_case(cases, case_name);
control = control_for_case(control, case_cfg, motor);

if strcmpi(controller_name, 'both')
    controller_list = {'c_dvmpc', 'wu2025'};
elseif strcmpi(controller_name, 'all')
    controller_list = {'conventional', 'c_dvmpc', 'wu2025'};
else
    controller_list = {controller_name};
end

outputs = struct();
for k = 1:numel(controller_list)
    name = controller_list{k};
    fprintf('Running %s / %s...\n', case_cfg.name, name);
    result = simulate_case(case_cfg, name, motor, inverter, control, sim);
    validate_full_simulation(result);
    metrics = calculate_metrics(result);
    save_case_results(result, metrics);
    try
        plot_steady_state(result);
        if strcmpi(name, 'wu2025') || strcmpi(name, 'c_dvmpc')
            plot_vector_sequence(result);
            plot_duty_ratio(result);
        end
        if ~isempty(strfind(case_cfg.name, 'step'))
            plot_dynamic_response(result);
        end
    catch plot_error
        warning('run_single_case:PlotFailed', 'Plot generation failed: %s', plot_error.message);
    end
    outputs.(name).result = result;
    outputs.(name).metrics = metrics;
end

if isfield(outputs, 'c_dvmpc') && isfield(outputs, 'wu2025')
    outputs.comparison = compare_c_dvmpc_wu(outputs.c_dvmpc.metrics, outputs.wu2025.metrics, case_cfg, sim);
    try
        plot_comparison(outputs.c_dvmpc.result, outputs.wu2025.result);
    catch plot_error
        warning('run_single_case:ComparisonPlotFailed', 'Comparison plot failed: %s', plot_error.message);
    end
end
end

function case_cfg = select_case(cases, case_name)
case_cfg = [];
for k = 1:numel(cases)
    if strcmpi(cases(k).name, case_name)
        case_cfg = cases(k);
        return;
    end
end
available = strjoin({cases.name}, ', ');
error('run_single_case:UnknownCase', 'Unknown case "%s". Available cases: %s', case_name, available);
end

function comparison = compare_c_dvmpc_wu(c_metrics, wu_metrics, case_cfg, sim)
comparison.case_name = case_cfg.name;
comparison.current_rmse_delta_A = wu_metrics.current_rmse_A - c_metrics.current_rmse_A;
comparison.thd_delta_percent = wu_metrics.phase_current_thd_percent - c_metrics.phase_current_thd_percent;
comparison.torque_ripple_delta_Nm = wu_metrics.torque_ripple_peak_to_peak_Nm - c_metrics.torque_ripple_peak_to_peak_Nm;
comparison.switching_frequency_delta_Hz = wu_metrics.average_leg_switching_frequency_Hz - c_metrics.average_leg_switching_frequency_Hz;
comparison.execution_time_delta_s = wu_metrics.mean_controller_time_s - c_metrics.mean_controller_time_s;

out_dir = fullfile(sim.results_root, 'tables');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
filename = fullfile(out_dir, [case_cfg.name '_c_dvmpc_vs_wu2025.csv']);
fid = fopen(filename, 'w');
if fid < 0
    error('run_single_case:FileOpenFailed', 'Could not write C-DVMPC comparison CSV.');
end
cleanup = onCleanup(@() fclose(fid));
fprintf(fid, 'metric,c_dvmpc,wu2025,wu_minus_c_dvmpc\n');
write_row(fid, 'current_rmse_A', c_metrics.current_rmse_A, wu_metrics.current_rmse_A);
write_row(fid, 'phase_current_thd_percent', c_metrics.phase_current_thd_percent, wu_metrics.phase_current_thd_percent);
write_row(fid, 'torque_ripple_peak_to_peak_Nm', c_metrics.torque_ripple_peak_to_peak_Nm, wu_metrics.torque_ripple_peak_to_peak_Nm);
write_row(fid, 'average_leg_switching_frequency_Hz', c_metrics.average_leg_switching_frequency_Hz, wu_metrics.average_leg_switching_frequency_Hz);
write_row(fid, 'mean_total_eval_count', c_metrics.mean_total_eval_count, wu_metrics.mean_total_eval_count);
write_row(fid, 'mean_controller_time_s', c_metrics.mean_controller_time_s, wu_metrics.mean_controller_time_s);
end

function write_row(fid, name, c_value, wu_value)
fprintf(fid, '%s,%.12g,%.12g,%.12g\n', name, c_value, wu_value, wu_value - c_value);
end
