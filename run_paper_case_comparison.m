function report = run_paper_case_comparison()
%RUN_PAPER_CASE_COMPARISON Compare C-DVMPC and Wu under paper-like cases.
initialize_paths();

motor = motor_params();
inverter = inverter_params();
control = control_params();
sim = simulation_params();

torque_constant = motor_torque_constant(motor);
limit_for_14Nm = 1.2 * 14.0 / torque_constant;
control.current_limit = max(control.current_limit, limit_for_14Nm);
control.speed_integrator_limit = control.current_limit;

cases = make_paper_cases();
controllers = {'c_dvmpc', 'wu2025'};
rows = {};
for c = 1:numel(cases)
    case_cfg = cases(c);
    outputs = struct();
    for k = 1:numel(controllers)
        name = controllers{k};
        fprintf('Running paper comparison %s / %s...\n', case_cfg.name, name);
        result = simulate_case(case_cfg, name, motor, inverter, control, sim);
        validate_full_simulation(result);
        metrics = calculate_metrics(result);
        save_case_results(result, metrics);
        outputs.(name).metrics = metrics;
        rows(end + 1, :) = make_row(case_cfg, name, metrics, control.current_limit); %#ok<AGROW>
    end
    write_case_comparison(case_cfg, outputs.c_dvmpc.metrics, outputs.wu2025.metrics, sim);
end

report.metrics = cell2table(rows, 'VariableNames', {'case_name','controller','current_limit_A', ...
    'current_rmse_A','phase_current_thd_percent','phase_current_thd_status', ...
    'torque_ripple_peak_to_peak_Nm','average_leg_switching_frequency_Hz','mean_total_eval_count'});
out_dir = fullfile(sim.results_root, 'tables');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
writetable(report.metrics, fullfile(out_dir, 'paper_case_c_dvmpc_wu_metrics.csv'));
end

function cases = make_paper_cases()
cases(1) = make_case('paper_steady_3000rpm_8Nm', 0.5, 3000, 3000, inf, 8.0, 8.0, inf);
cases(2) = make_case('paper_speed_step_2500_to_3000rpm_8Nm', 0.5, 2500, 3000, 0.2, 8.0, 8.0, inf);
cases(3) = make_case('paper_load_step_0_to_14Nm_3000rpm', 0.5, 3000, 3000, inf, 0.0, 14.0, 0.2);
end

function c = make_case(name, t_end, speed_initial_rpm, speed_final_rpm, speed_step_time, load_initial, load_final, load_step_time)
motor = motor_params();
c.name = name;
c.t_end = t_end;
c.id_ref = 0;
c.initial_speed_rpm = speed_initial_rpm;
c.initial_id = 0;
c.initial_iq = torque_to_iq(load_initial, motor);
c.speed_profile.initial_rpm = speed_initial_rpm;
c.speed_profile.final_rpm = speed_final_rpm;
c.speed_profile.step_time = speed_step_time;
c.load_profile.initial_torque = load_initial;
c.load_profile.final_torque = load_final;
c.load_profile.step_time = load_step_time;
end

function row = make_row(case_cfg, controller, metrics, current_limit)
row = {case_cfg.name, controller, current_limit, metrics.current_rmse_A, ...
    metrics.phase_current_thd_percent, metrics.phase_current_thd_status, ...
    metrics.torque_ripple_peak_to_peak_Nm, metrics.average_leg_switching_frequency_Hz, ...
    metrics.mean_total_eval_count};
end

function write_case_comparison(case_cfg, c_metrics, wu_metrics, sim)
out_dir = fullfile(sim.results_root, 'tables');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
filename = fullfile(out_dir, [case_cfg.name '_c_dvmpc_vs_wu2025.csv']);
fid = fopen(filename, 'w');
if fid < 0
    error('run_paper_case_comparison:FileOpenFailed', 'Could not write comparison CSV.');
end
cleanup = onCleanup(@() fclose(fid));
fprintf(fid, 'metric,c_dvmpc,wu2025,wu_minus_c_dvmpc\n');
write_row(fid, 'current_rmse_A', c_metrics.current_rmse_A, wu_metrics.current_rmse_A);
write_row(fid, 'phase_current_thd_percent', c_metrics.phase_current_thd_percent, wu_metrics.phase_current_thd_percent);
write_row(fid, 'torque_ripple_peak_to_peak_Nm', c_metrics.torque_ripple_peak_to_peak_Nm, wu_metrics.torque_ripple_peak_to_peak_Nm);
write_row(fid, 'average_leg_switching_frequency_Hz', c_metrics.average_leg_switching_frequency_Hz, wu_metrics.average_leg_switching_frequency_Hz);
write_row(fid, 'mean_total_eval_count', c_metrics.mean_total_eval_count, wu_metrics.mean_total_eval_count);
end

function write_row(fid, name, c_value, wu_value)
fprintf(fid, '%s,%.12g,%.12g,%.12g\n', name, c_value, wu_value, wu_value - c_value);
end
