function report = run_wu2025_algorithm_alignment()
%RUN_WU2025_ALGORITHM_ALIGNMENT Sweep paper-faithful P-DVMPC interpretations.
initialize_paths();

motor = motor_params();
inverter = inverter_params();
base_control = control_params();
sim = simulation_params();
sim.results_root = fullfile(sim.results_root, 'wu2025_algorithm_alignment');
base_results_root = sim.results_root;

torque_constant = 1.5 * motor.pole_pairs * motor.psi_f;
limit_for_14Nm = 1.2 * 14.0 / torque_constant;
base_control.current_limit = max(base_control.current_limit, limit_for_14Nm);
base_control.speed_integrator_limit = base_control.current_limit;

cases = make_paper_cases();

previous_voltage_modes = {'equivalent', 'last_vector'};
prediction_error_modes = {'v1_minus_sample', 'v1_minus_delay_compensated'};
second_error_models = {'affine_c', 'no_affine_c', ...
    'delta_voltage_no_c', 'delta_voltage_with_c'};
duration_g1_modes = {'tracking_cost', 'total_cost'};

rows = {};
c_rows = {};
for v = 1:numel(previous_voltage_modes)
    sim.previous_dual_voltage_mode = previous_voltage_modes{v};
    sim.results_root = fullfile(base_results_root, previous_voltage_modes{v});
    c_reference = run_c_reference(cases, motor, inverter, base_control, sim);
    c_rows = [c_rows; c_reference_rows(c_reference, previous_voltage_modes{v})]; %#ok<AGROW>

    for p = 1:numel(prediction_error_modes)
        for e = 1:numel(second_error_models)
            for d = 1:numel(duration_g1_modes)
                control = base_control;
                control.wu_prediction_error_mode = prediction_error_modes{p};
                control.wu_second_error_model = second_error_models{e};
                control.wu_duration_g1_mode = duration_g1_modes{d};

                for c = 1:numel(cases)
                    case_cfg = cases(c);
                    fprintf('Running Wu algorithm alignment %s / %s / %s / %s / %s...\n', ...
                        previous_voltage_modes{v}, prediction_error_modes{p}, ...
                        second_error_models{e}, duration_g1_modes{d}, case_cfg.name);
                    result = simulate_case(case_cfg, 'wu2025', motor, inverter, control, sim);
                    validate_full_simulation(result);
                    metrics = calculate_metrics(result);
                    extra = transient_alignment_metrics(result);
                    save_case_results(result, metrics);

                    c_metrics = c_reference(c).metrics;
                    c_extra = c_reference(c).extra;
                    rows(end + 1, :) = {previous_voltage_modes{v}, prediction_error_modes{p}, ...
                        second_error_models{e}, duration_g1_modes{d}, case_cfg.name, ...
                        metrics.current_rmse_A, metrics.phase_current_thd_percent, ...
                        metrics.phase_current_thd_status, metrics.torque_ripple_peak_to_peak_Nm, ...
                        metrics.average_leg_switching_frequency_Hz, metrics.mean_total_eval_count, ...
                        extra.peak_speed_error_rpm, extra.peak_iq_error_A, ...
                        metrics.current_rmse_A - c_metrics.current_rmse_A, ...
                        metrics.torque_ripple_peak_to_peak_Nm - c_metrics.torque_ripple_peak_to_peak_Nm, ...
                        metrics.average_leg_switching_frequency_Hz / c_metrics.average_leg_switching_frequency_Hz, ...
                        extra.peak_speed_error_rpm - c_extra.peak_speed_error_rpm, ...
                        extra.peak_iq_error_A - c_extra.peak_iq_error_A}; %#ok<AGROW>
                end
            end
        end
    end
end

report.metrics = cell2table(rows, 'VariableNames', {'previous_voltage_mode', ...
    'prediction_error_mode','second_error_model','duration_g1_mode','case_name', ...
    'current_rmse_A','phase_current_thd_percent','phase_current_thd_status', ...
    'torque_ripple_peak_to_peak_Nm','average_leg_switching_frequency_Hz', ...
    'mean_total_eval_count','peak_speed_error_rpm','peak_iq_error_A', ...
    'current_rmse_delta_vs_c_A','torque_pp_delta_vs_c_Nm', ...
    'switching_ratio_vs_c','peak_speed_error_delta_vs_c_rpm', ...
    'peak_iq_error_delta_vs_c_A'});
report.summary = summarize_variants(report.metrics);
report.c_reference = cell2table(c_rows, 'VariableNames', {'previous_voltage_mode', ...
    'case_name','current_rmse_A','phase_current_thd_percent','phase_current_thd_status', ...
    'torque_ripple_peak_to_peak_Nm','average_leg_switching_frequency_Hz', ...
    'mean_total_eval_count','peak_speed_error_rpm','peak_iq_error_A'});

out_dir = fullfile(base_results_root, 'tables');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
writetable(report.metrics, fullfile(out_dir, 'wu2025_algorithm_alignment_metrics.csv'));
writetable(report.summary, fullfile(out_dir, 'wu2025_algorithm_alignment_summary.csv'));
writetable(report.c_reference, fullfile(out_dir, 'c_dvmpc_reference_metrics.csv'));
end

function rows = c_reference_rows(ref, previous_voltage_mode)
rows = {};
for k = 1:numel(ref)
    metrics = ref(k).metrics;
    extra = ref(k).extra;
    rows(end + 1, :) = {previous_voltage_mode, ref(k).case_name, metrics.current_rmse_A, ...
        metrics.phase_current_thd_percent, metrics.phase_current_thd_status, ...
        metrics.torque_ripple_peak_to_peak_Nm, metrics.average_leg_switching_frequency_Hz, ...
        metrics.mean_total_eval_count, extra.peak_speed_error_rpm, extra.peak_iq_error_A}; %#ok<AGROW>
end
end

function ref = run_c_reference(cases, motor, inverter, control, sim)
ref = struct([]);
for c = 1:numel(cases)
    case_cfg = cases(c);
    fprintf('Running C-DVMPC reference / %s...\n', case_cfg.name);
    result = simulate_case(case_cfg, 'c_dvmpc', motor, inverter, control, sim);
    validate_full_simulation(result);
    metrics = calculate_metrics(result);
    extra = transient_alignment_metrics(result);
    save_case_results(result, metrics);
    ref(c).case_name = case_cfg.name; %#ok<AGROW>
    ref(c).metrics = metrics;
    ref(c).extra = extra;
end
end

function summary = summarize_variants(T)
keys = unique(strcat(T.previous_voltage_mode, "|", T.prediction_error_mode, "|", ...
    T.second_error_model, "|", T.duration_g1_mode), 'stable');
rows = {};
for k = 1:numel(keys)
    parts = split(keys{k}, "|");
    mask = strcmp(T.previous_voltage_mode, parts{1}) & ...
        strcmp(T.prediction_error_mode, parts{2}) & ...
        strcmp(T.second_error_model, parts{3}) & ...
        strcmp(T.duration_g1_mode, parts{4});
    S = T(mask, :);
    dynamic = S(contains(S.case_name, 'speed_step') | contains(S.case_name, 'load_step'), :);

    current_better_count = sum(S.current_rmse_delta_vs_c_A < 0);
    torque_better_count = sum(S.torque_pp_delta_vs_c_Nm < 0);
    dynamic_speed_better_count = sum(dynamic.peak_speed_error_delta_vs_c_rpm < 0);
    low_switching_count = sum(S.switching_ratio_vs_c < 0.9);
    eval_ok = abs(mean(S.mean_total_eval_count) - 11) < 1e-9;

    paper_like_score = current_better_count + torque_better_count + ...
        dynamic_speed_better_count + low_switching_count + eval_ok - ...
        0.25 * max(0, mean(S.switching_ratio_vs_c) - 1);

    rows(end + 1, :) = {parts{1}, parts{2}, parts{3}, parts{4}, mean(S.current_rmse_A), ...
        mean(S.torque_ripple_peak_to_peak_Nm), mean(S.average_leg_switching_frequency_Hz), ...
        mean(S.switching_ratio_vs_c), mean(S.mean_total_eval_count), ...
        current_better_count, torque_better_count, dynamic_speed_better_count, ...
        low_switching_count, paper_like_score}; %#ok<AGROW>
end
summary = cell2table(rows, 'VariableNames', {'previous_voltage_mode', ...
    'prediction_error_mode','second_error_model','duration_g1_mode','mean_current_rmse_A', ...
    'mean_torque_pp_Nm','mean_avg_leg_switching_Hz','mean_switching_ratio_vs_c', ...
    'mean_total_eval_count','current_better_count','torque_better_count', ...
    'dynamic_speed_better_count','low_switching_count','paper_like_score'});
summary = sortrows(summary, 'paper_like_score', 'descend');
end

function T = make_c_table(ref)
rows = {};
for k = 1:numel(ref)
    metrics = ref(k).metrics;
    extra = ref(k).extra;
    rows(end + 1, :) = {ref(k).case_name, metrics.current_rmse_A, ...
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
