function sweep = run_paper_algo_formula_sweep()
%RUN_PAPER_ALGO_FORMULA_SWEEP Search paper-formula interpretations on paper cases.
initialize_paths();
motor = motor_params();
inverter = inverter_params();
inverter.Vdc = 300;
base_control = control_params();
base_sim = simulation_params();
cases = paper_cases_local();

first_modes = {'tracking_cost', 'total_cost'};
delay_modes = {'ignored', 'one_step'};
error_models = {'delta_voltage_no_c', 'delta_voltage_with_c', 'affine_c'};
duration_g1_modes = {'tracking_cost', 'total_cost'};
duration_formula_modes = {'inverse_cost', 'direct_cost'};
angle_modes = {'current', 'one_step_ahead'};
application_modes = {'average'};
previous_voltage_modes = {'last_vector', 'equivalent'};
lambda_values = 0.5;

rows = {};
idx = 0;
for a = 1:numel(first_modes)
for b = 1:numel(delay_modes)
for c = 1:numel(error_models)
for d = 1:numel(duration_g1_modes)
for e = 1:numel(duration_formula_modes)
for f = 1:numel(angle_modes)
for g = 1:numel(previous_voltage_modes)
for h = 1:numel(lambda_values)
    control = base_control;
    control.lambda = lambda_values(h);
    control.speed_kp = 1.2;
    control.speed_ki = 120;
    control.wu_first_selection_mode = first_modes{a};
    control.wu_delay_compensation_mode = delay_modes{b};
    control.wu_prediction_error_mode = 'v1_minus_sample';
    control.wu_second_error_model = error_models{c};
    control.wu_duration_g1_mode = duration_g1_modes{d};
    control.wu_duration_formula_mode = duration_formula_modes{e};
    control.prediction_voltage_angle_mode = angle_modes{f};
    sim = base_sim;
    sim.dual_application_mode = application_modes{1};
    sim.dual_sequence_mode = 'v1_then_v2';
    sim.previous_dual_voltage_mode = previous_voltage_modes{g};

    torque_constant = 1.5 * motor.pole_pairs * motor.psi_f;
    control.current_limit = max(control.current_limit, 1.2 * 14.0 / torque_constant);
    control.speed_integrator_limit = control.current_limit;

    summary = evaluate_cases(cases, motor, inverter, control, sim);
    idx = idx + 1;
    rows(idx, :) = {idx, first_modes{a}, delay_modes{b}, error_models{c}, ...
        duration_g1_modes{d}, duration_formula_modes{e}, angle_modes{f}, ...
        previous_voltage_modes{g}, lambda_values(h), summary.score, ...
        summary.mean_rmse_A, summary.mean_thd_percent, summary.mean_torque_pp_Nm, ...
        summary.max_torque_pp_Nm, summary.max_iq_pp_A, summary.mean_speed_error_rpm, ...
        summary.mean_switching_Hz, summary.eval_count_ok, summary.failed_count}; %#ok<AGROW>
end
end
end
end
end
end
end
end

sweep = cell2table(rows, 'VariableNames', {'idx', 'first_mode', 'delay_mode', ...
    'error_model', 'duration_g1_mode', 'duration_formula_mode', 'angle_mode', ...
    'previous_voltage_mode', 'lambda', 'score', 'mean_rmse_A', 'mean_thd_percent', ...
    'mean_torque_pp_Nm', 'max_torque_pp_Nm', 'max_iq_pp_A', ...
    'mean_speed_error_rpm', 'mean_switching_Hz', 'eval_count_ok', 'failed_count'});
sweep = sortrows(sweep, 'score');

out_dir = fullfile(base_sim.results_root, 'paper_algo_iter');
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end
writetable(sweep, fullfile(out_dir, 'paper_algo_formula_sweep.csv'));
disp(sweep(1:min(20, height(sweep)), :));
end

function summary = evaluate_cases(cases, motor, inverter, control, sim)
rmse = NaN(1, numel(cases));
thd = NaN(1, numel(cases));
torque_pp = NaN(1, numel(cases));
iq_pp = NaN(1, numel(cases));
speed_error = NaN(1, numel(cases));
switching = NaN(1, numel(cases));
eval_count = NaN(1, numel(cases));
failed = 0;
for k = 1:numel(cases)
    try
        result = simulate_case(cases(k), 'wu2025', motor, inverter, control, sim);
        validate_full_simulation(result);
        metrics = calculate_metrics(result);
        absolute = absolute_metrics(result.logs);
        rmse(k) = metrics.current_rmse_A;
        thd(k) = metrics.phase_current_thd_percent;
        torque_pp(k) = absolute.torque_pp_Nm;
        iq_pp(k) = absolute.iq_pp_A;
        speed_error(k) = absolute.speed_mean_error_rpm;
        switching(k) = absolute.switching_frequency_Hz;
        eval_count(k) = absolute.mean_total_eval_count;
    catch
        failed = failed + 1;
    end
end
summary.mean_rmse_A = mean(rmse, 'omitnan');
summary.mean_thd_percent = mean(thd, 'omitnan');
summary.mean_torque_pp_Nm = mean(torque_pp, 'omitnan');
summary.max_torque_pp_Nm = max(torque_pp, [], 'omitnan');
summary.max_iq_pp_A = max(iq_pp, [], 'omitnan');
summary.mean_speed_error_rpm = mean(speed_error, 'omitnan');
summary.mean_switching_Hz = mean(switching, 'omitnan');
summary.eval_count_ok = all(abs(eval_count - 11) < 1e-9);
summary.failed_count = failed;
summary.score = 1000 * failed + ...
    80 * double(~summary.eval_count_ok) + ...
    4.0 * summary.mean_torque_pp_Nm + ...
    0.25 * summary.max_iq_pp_A + ...
    0.4 * summary.mean_rmse_A + ...
    0.2 * summary.mean_thd_percent + ...
    0.4 * summary.mean_speed_error_rpm + ...
    0.001 * abs(summary.mean_switching_Hz - 10000);
end

function absolute = absolute_metrics(logs)
steady = logs.t >= 0.5 * max(logs.t);
sw = calculate_switching_frequency(logs.t(steady), logs.switch_transition(steady));
absolute.iq_pp_A = peak_to_peak_local(logs.iq(steady));
absolute.torque_pp_Nm = peak_to_peak_local(logs.torque_e(steady));
absolute.speed_mean_error_rpm = mean(abs(logs.speed_rpm(steady) - logs.omega_ref_rpm(steady)), 'omitnan');
absolute.switching_frequency_Hz = sw.average_leg_switching_frequency_Hz;
absolute.mean_total_eval_count = mean(logs.total_eval_count(steady), 'omitnan');
end

function cases = paper_cases_local()
cases(1) = make_case_local('paper_steady_3000rpm_8Nm', 0.5, 3000, 3000, inf, 8.0, 8.0, inf);
cases(2) = make_case_local('paper_speed_step_2500_to_3000rpm_8Nm', 0.5, 2500, 3000, 0.2, 8.0, 8.0, inf);
cases(3) = make_case_local('paper_load_step_0_to_14Nm_3000rpm', 0.5, 3000, 3000, inf, 0.0, 14.0, 0.2);
end

function c = make_case_local(name, t_end, speed_initial_rpm, speed_final_rpm, speed_step_time, load_initial, load_final, load_step_time)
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

function value = peak_to_peak_local(x)
x = x(isfinite(x));
if isempty(x)
    value = NaN;
else
    value = max(x) - min(x);
end
end
