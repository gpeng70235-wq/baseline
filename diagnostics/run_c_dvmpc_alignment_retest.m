function report = run_c_dvmpc_alignment_retest()
%RUN_C_DVMPC_ALIGNMENT_RETEST Compare C-DVMPC sequence-order interpretations.
initialize_paths();

motor = motor_params();
inverter = inverter_params();
base_control = control_params();
sim = simulation_params();
sim.results_root = fullfile(sim.results_root, 'c_dvmpc_alignment_retest');

torque_constant = 1.5 * motor.pole_pairs * motor.psi_f;
limit_for_14Nm = 1.2 * 14.0 / torque_constant;
base_control.current_limit = max(base_control.current_limit, limit_for_14Nm);
base_control.speed_integrator_limit = base_control.current_limit;

cases = make_paper_cases();
order_modes = {'enumerated','reverse','lower_cost_first','higher_cost_first'};
rows = {};
for m = 1:numel(order_modes)
    control = base_control;
    control.c_dvmpc_order_mode = order_modes{m};
    for c = 1:numel(cases)
        case_cfg = cases(c);
        fprintf('Running C-DVMPC alignment %s / %s...\n', order_modes{m}, case_cfg.name);
        result = simulate_case(case_cfg, 'c_dvmpc', motor, inverter, control, sim);
        validate_full_simulation(result);
        metrics = calculate_metrics(result);
        save_case_results(result, metrics);
        rows(end + 1, :) = {order_modes{m}, case_cfg.name, metrics.current_rmse_A, ...
            metrics.phase_current_thd_percent, metrics.phase_current_thd_status, ...
            metrics.torque_ripple_peak_to_peak_Nm, metrics.average_leg_switching_frequency_Hz, ...
            metrics.mean_total_eval_count}; %#ok<AGROW>
    end
end

report.metrics = cell2table(rows, 'VariableNames', {'order_mode','case_name', ...
    'current_rmse_A','phase_current_thd_percent','phase_current_thd_status', ...
    'torque_ripple_peak_to_peak_Nm','average_leg_switching_frequency_Hz','mean_total_eval_count'});
out_dir = fullfile(sim.results_root, 'tables');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
writetable(report.metrics, fullfile(out_dir, 'c_dvmpc_order_alignment_metrics.csv'));
report.summary = summarize_modes(report.metrics);
writetable(report.summary, fullfile(out_dir, 'c_dvmpc_order_alignment_summary.csv'));
end

function summary = summarize_modes(T)
modes = unique(T.order_mode, 'stable');
rows = {};
for k = 1:numel(modes)
    S = T(strcmp(T.order_mode, modes{k}), :);
    rows(end + 1, :) = {modes{k}, mean(S.current_rmse_A), ...
        mean(S.torque_ripple_peak_to_peak_Nm), ...
        mean(S.average_leg_switching_frequency_Hz), ...
        mean(S.mean_total_eval_count)}; %#ok<AGROW>
end
summary = cell2table(rows, 'VariableNames', {'order_mode','mean_current_rmse_A', ...
    'mean_torque_pp_Nm','mean_avg_leg_switching_Hz','mean_total_eval_count'});
end

function cases = make_paper_cases()
cases(1) = make_case('paper_steady_3000rpm_8Nm', 0.5, 3000, 3000, inf, 8.0, 8.0, inf);
cases(2) = make_case('paper_speed_step_2500_to_3000rpm_8Nm', 0.5, 2500, 3000, 0.2, 8.0, 8.0, inf);
cases(3) = make_case('paper_load_step_0_to_14Nm_3000rpm', 0.5, 3000, 3000, inf, 0.0, 14.0, 0.2);
end

function c = make_case(name, t_end, speed_initial_rpm, speed_final_rpm, speed_step_time, load_initial, load_final, load_step_time)
c.name = name;
c.t_end = t_end;
c.id_ref = 0;
c.initial_speed_rpm = speed_initial_rpm;
c.initial_id = 0;
c.initial_iq = load_initial / 0.36;
c.speed_profile.initial_rpm = speed_initial_rpm;
c.speed_profile.final_rpm = speed_final_rpm;
c.speed_profile.step_time = speed_step_time;
c.load_profile.initial_torque = load_initial;
c.load_profile.final_torque = load_final;
c.load_profile.step_time = load_step_time;
end
