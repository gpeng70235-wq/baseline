function report = run_c_dvmpc_fast_alignment()
%RUN_C_DVMPC_FAST_ALIGNMENT Urgent C-DVMPC baseline alignment sweep.
initialize_paths();

motor = motor_params();
inverter = inverter_params();
base_control = control_params();
sim = simulation_params();
sim.results_root = fullfile(sim.results_root, 'c_dvmpc_fast_alignment');

torque_constant = 1.5 * motor.pole_pairs * motor.psi_f;
limit_for_14Nm = 1.2 * 14.0 / torque_constant;
base_control.current_limit = max(base_control.current_limit, limit_for_14Nm);
base_control.speed_integrator_limit = base_control.current_limit;

cases = make_paper_cases();
selection_modes = {'synthesized_cost', 'sum_individual_costs', ...
    'duration_weighted_individual_costs', 'worst_individual_cost', ...
    'first_vector_priority', 'second_vector_priority'};
order_modes = {'enumerated', 'lower_cost_first', 'higher_cost_first'};

wu = run_wu_reference(cases, motor, inverter, base_control, sim);
rows = {};
for s = 1:numel(selection_modes)
    for o = 1:numel(order_modes)
        control = base_control;
        control.c_dvmpc_selection_mode = selection_modes{s};
        control.c_dvmpc_order_mode = order_modes{o};

        for c = 1:numel(cases)
            case_cfg = cases(c);
            fprintf('Running C-DVMPC fast alignment %s / %s / %s...\n', ...
                selection_modes{s}, order_modes{o}, case_cfg.name);
            result = simulate_case(case_cfg, 'c_dvmpc', motor, inverter, control, sim);
            validate_full_simulation(result);
            metrics = calculate_metrics(result);
            extra = transient_alignment_metrics(result);
            save_case_results(result, metrics);

            wu_metrics = wu(c).metrics;
            wu_extra = wu(c).extra;
            rows(end + 1, :) = {selection_modes{s}, order_modes{o}, case_cfg.name, ...
                metrics.current_rmse_A, metrics.phase_current_thd_percent, ...
                metrics.phase_current_thd_status, metrics.torque_ripple_peak_to_peak_Nm, ...
                metrics.average_leg_switching_frequency_Hz, metrics.mean_total_eval_count, ...
                extra.peak_speed_error_rpm, extra.peak_iq_error_A, ...
                metrics.current_rmse_A - wu_metrics.current_rmse_A, ...
                metrics.torque_ripple_peak_to_peak_Nm - wu_metrics.torque_ripple_peak_to_peak_Nm, ...
                metrics.average_leg_switching_frequency_Hz / wu_metrics.average_leg_switching_frequency_Hz, ...
                extra.peak_speed_error_rpm - wu_extra.peak_speed_error_rpm, ...
                extra.peak_iq_error_A - wu_extra.peak_iq_error_A}; %#ok<AGROW>
        end
    end
end

report.metrics = cell2table(rows, 'VariableNames', {'selection_mode','order_mode','case_name', ...
    'current_rmse_A','phase_current_thd_percent','phase_current_thd_status', ...
    'torque_ripple_peak_to_peak_Nm','average_leg_switching_frequency_Hz','mean_total_eval_count', ...
    'peak_speed_error_rpm','peak_iq_error_A','current_rmse_delta_vs_wu_A', ...
    'torque_pp_delta_vs_wu_Nm','switching_ratio_vs_wu', ...
    'peak_speed_error_delta_vs_wu_rpm','peak_iq_error_delta_vs_wu_A'});
report.summary = summarize_variants(report.metrics);
report.wu_reference = make_wu_table(wu);

out_dir = fullfile(sim.results_root, 'tables');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
writetable(report.metrics, fullfile(out_dir, 'c_dvmpc_fast_alignment_metrics.csv'));
writetable(report.summary, fullfile(out_dir, 'c_dvmpc_fast_alignment_summary.csv'));
writetable(report.wu_reference, fullfile(out_dir, 'wu_reference_metrics.csv'));
end

function wu = run_wu_reference(cases, motor, inverter, control, sim)
wu = struct([]);
for c = 1:numel(cases)
    case_cfg = cases(c);
    fprintf('Running Wu reference / %s...\n', case_cfg.name);
    result = simulate_case(case_cfg, 'wu2025', motor, inverter, control, sim);
    validate_full_simulation(result);
    metrics = calculate_metrics(result);
    extra = transient_alignment_metrics(result);
    save_case_results(result, metrics);
    wu(c).case_name = case_cfg.name; %#ok<AGROW>
    wu(c).metrics = metrics;
    wu(c).extra = extra;
end
end

function summary = summarize_variants(T)
keys = unique(strcat(T.selection_mode, "|", T.order_mode), 'stable');
rows = {};
for k = 1:numel(keys)
    parts = split(keys{k}, "|");
    mask = strcmp(T.selection_mode, parts{1}) & strcmp(T.order_mode, parts{2});
    S = T(mask, :);
    dynamic = S(contains(S.case_name, 'speed_step') | contains(S.case_name, 'load_step'), :);
    steady = S(contains(S.case_name, 'steady_3000rpm_8Nm'), :);

    mean_switching_ratio = mean(S.switching_ratio_vs_wu);
    dynamic_current_worse_count = sum(dynamic.current_rmse_delta_vs_wu_A > 0);
    dynamic_torque_worse_count = sum(dynamic.torque_pp_delta_vs_wu_Nm > 0);
    dynamic_speed_worse_count = sum(dynamic.peak_speed_error_delta_vs_wu_rpm > 0);
    steady_superior = steady.current_rmse_delta_vs_wu_A <= 0;

    paper_like_score = mean_switching_ratio + 0.25 * dynamic_current_worse_count + ...
        0.25 * dynamic_torque_worse_count + 0.25 * dynamic_speed_worse_count + ...
        0.25 * steady_superior - 10 * abs(mean(S.mean_total_eval_count) - 54);

    rows(end + 1, :) = {parts{1}, parts{2}, mean(S.current_rmse_A), ...
        mean(S.torque_ripple_peak_to_peak_Nm), mean(S.average_leg_switching_frequency_Hz), ...
        mean_switching_ratio, mean(S.mean_total_eval_count), dynamic_current_worse_count, ...
        dynamic_torque_worse_count, dynamic_speed_worse_count, steady_superior, paper_like_score}; %#ok<AGROW>
end
summary = cell2table(rows, 'VariableNames', {'selection_mode','order_mode', ...
    'mean_current_rmse_A','mean_torque_pp_Nm','mean_avg_leg_switching_Hz', ...
    'mean_switching_ratio_vs_wu','mean_total_eval_count','dynamic_current_worse_count', ...
    'dynamic_torque_worse_count','dynamic_speed_worse_count','steady_current_superior_to_wu', ...
    'paper_like_score'});
summary = sortrows(summary, 'paper_like_score', 'descend');
end

function T = make_wu_table(wu)
rows = {};
for k = 1:numel(wu)
    metrics = wu(k).metrics;
    extra = wu(k).extra;
    rows(end + 1, :) = {wu(k).case_name, metrics.current_rmse_A, ...
        metrics.phase_current_thd_percent, metrics.phase_current_thd_status, ...
        metrics.torque_ripple_peak_to_peak_Nm, metrics.average_leg_switching_frequency_Hz, ...
        metrics.mean_total_eval_count, extra.peak_speed_error_rpm, extra.peak_iq_error_A}; %#ok<AGROW>
end
T = cell2table(rows, 'VariableNames', {'case_name','current_rmse_A', ...
    'phase_current_thd_percent','phase_current_thd_status','torque_ripple_peak_to_peak_Nm', ...
    'average_leg_switching_frequency_Hz','mean_total_eval_count', ...
    'peak_speed_error_rpm','peak_iq_error_A'});
end

function extra = transient_alignment_metrics(result)
logs = result.logs;
case_name = result.case.name;
extra.peak_speed_error_rpm = NaN;
extra.peak_iq_error_A = NaN;

if contains(case_name, 'speed_step')
    mask = logs.t >= result.case.speed_profile.step_time & logs.t <= result.case.speed_profile.step_time + 0.15;
elseif contains(case_name, 'load_step')
    mask = logs.t >= result.case.load_profile.step_time & logs.t <= result.case.load_profile.step_time + 0.15;
else
    mask = logs.t >= logs.t(end) * 0.5;
end

if any(mask)
    extra.peak_speed_error_rpm = max(abs(logs.speed_rpm(mask) - logs.omega_ref_rpm(mask)));
    extra.peak_iq_error_A = max(abs(logs.iq(mask) - logs.iq_ref(mask)));
end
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
