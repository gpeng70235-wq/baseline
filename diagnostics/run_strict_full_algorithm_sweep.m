function sweep = run_strict_full_algorithm_sweep()
%RUN_STRICT_FULL_ALGORITHM_SWEEP Sweep paper-interpretation variants.
initialize_paths();
motor = motor_params();
inverter = inverter_params();
inverter.Vdc = 300;
base_control = control_params();
base_sim = simulation_params();
cases = strict_full_cases_local();

delay_modes = {'ignored', 'one_step'};
error_models = {'delta_voltage_no_c', 'delta_voltage_with_c', 'affine_c', 'no_affine_c'};
duration_g1_modes = {'tracking_cost', 'total_cost'};
angle_modes = {'current', 'one_step_ahead'};
application_modes = {'piecewise', 'average'};

rows = {};
idx = 0;
for a = 1:numel(delay_modes)
for b = 1:numel(error_models)
for c = 1:numel(duration_g1_modes)
for d = 1:numel(angle_modes)
for e = 1:numel(application_modes)
    control = base_control;
    control.lambda = 0.5;
    control.speed_kp = 1.2;
    control.speed_ki = 120;
    control.wu_delay_compensation_mode = delay_modes{a};
    control.wu_prediction_error_mode = 'v1_minus_sample';
    control.wu_first_selection_mode = 'total_cost';
    control.wu_second_error_model = error_models{b};
    control.wu_duration_g1_mode = duration_g1_modes{c};
    control.wu_duration_formula_mode = 'inverse_cost';
    control.prediction_voltage_angle_mode = angle_modes{d};
    sim = base_sim;
    sim.dual_application_mode = application_modes{e};
    sim.dual_sequence_mode = 'v1_then_v2';
    sim.previous_dual_voltage_mode = 'last_vector';

    torque_constant = 1.5 * motor.pole_pairs * motor.psi_f;
    limit_for_14Nm = 1.2 * 14.0 / torque_constant;
    control.current_limit = max(control.current_limit, limit_for_14Nm);
    control.speed_integrator_limit = control.current_limit;

    summary = evaluate_combo(cases, motor, inverter, control, sim);
    idx = idx + 1;
    rows(idx, :) = {idx, delay_modes{a}, error_models{b}, duration_g1_modes{c}, ...
        angle_modes{d}, application_modes{e}, summary.score, summary.overall_pass_count, ...
        summary.eval_pass_count, summary.switch_pass_count, summary.stability_pass_count, ...
        summary.max_speed_error_rpm, summary.mean_speed_error_rpm, summary.max_torque_pp_Nm, ...
        summary.max_iq_pp_A, summary.mean_switching_Hz, summary.failed_count}; %#ok<AGROW>
end
end
end
end
end

sweep = cell2table(rows, 'VariableNames', {'idx', 'delay_mode', 'error_model', ...
    'duration_g1_mode', 'angle_mode', 'application_mode', 'score', ...
    'overall_pass_count', 'eval_pass_count', 'switch_pass_count', ...
    'stability_pass_count', 'max_speed_error_rpm', 'mean_speed_error_rpm', ...
    'max_torque_pp_Nm', 'max_iq_pp_A', 'mean_switching_Hz', 'failed_count'});
sweep = sortrows(sweep, 'score');

out_dir = fullfile(base_sim.results_root, 'strict_full');
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end
writetable(sweep, fullfile(out_dir, 'strict_full_algorithm_sweep.csv'));
disp(sweep(1:min(20, height(sweep)), :));
end

function summary = evaluate_combo(cases, motor, inverter, control, sim)
overall_pass = 0;
eval_pass = 0;
switch_pass = 0;
stability_pass = 0;
failed_count = 0;
speed_errors = NaN(1, numel(cases));
torque_pp = NaN(1, numel(cases));
iq_pp = NaN(1, numel(cases));
switching = NaN(1, numel(cases));

for k = 1:numel(cases)
    try
        result = simulate_case(cases(k), 'wu2025', motor, inverter, control, sim);
        validate_full_simulation(result);
        absolute = absolute_case_metrics_local(result.logs);
        pass = judge_case_local(absolute, cases(k).name);
        overall_pass = overall_pass + double(pass.overall);
        eval_pass = eval_pass + double(pass.eval);
        switch_pass = switch_pass + double(pass.switch);
        stability_pass = stability_pass + double(pass.stability);
        speed_errors(k) = absolute.speed_mean_error_rpm;
        torque_pp(k) = absolute.torque_pp_Nm;
        iq_pp(k) = absolute.iq_pp_A;
        switching(k) = absolute.switching_frequency_Hz;
    catch
        failed_count = failed_count + 1;
    end
end

summary.overall_pass_count = overall_pass;
summary.eval_pass_count = eval_pass;
summary.switch_pass_count = switch_pass;
summary.stability_pass_count = stability_pass;
summary.failed_count = failed_count;
summary.max_speed_error_rpm = max(speed_errors, [], 'omitnan');
summary.mean_speed_error_rpm = mean(speed_errors, 'omitnan');
summary.max_torque_pp_Nm = max(torque_pp, [], 'omitnan');
summary.max_iq_pp_A = max(iq_pp, [], 'omitnan');
summary.mean_switching_Hz = mean(switching, 'omitnan');
summary.score = ...
    1000 * failed_count + ...
    100 * (numel(cases) - overall_pass) + ...
    20 * (numel(cases) - stability_pass) + ...
    0.05 * summary.max_speed_error_rpm + ...
    0.5 * summary.max_torque_pp_Nm + ...
    0.2 * summary.max_iq_pp_A + ...
    0.001 * abs(summary.mean_switching_Hz - 10000);
end

function cases = strict_full_cases_local()
base = test_cases();
paper(1) = make_case_local('paper_steady_3000rpm_8Nm', 0.5, 3000, 3000, inf, 8.0, 8.0, inf);
paper(2) = make_case_local('paper_speed_step_2500_to_3000rpm_8Nm', 0.5, 2500, 3000, 0.2, 8.0, 8.0, inf);
paper(3) = make_case_local('paper_load_step_0_to_14Nm_3000rpm', 0.5, 3000, 3000, inf, 0.0, 14.0, 0.2);
cases = [base, paper];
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

function absolute = absolute_case_metrics_local(logs)
steady = logs.t >= 0.5 * max(logs.t);
sw = calculate_switching_frequency(logs.t(steady), logs.switch_transition(steady));
absolute.speed_pp_rpm = peak_to_peak_local(logs.speed_rpm(steady));
absolute.id_pp_A = peak_to_peak_local(logs.id(steady));
absolute.iq_pp_A = peak_to_peak_local(logs.iq(steady));
absolute.torque_pp_Nm = peak_to_peak_local(logs.torque_e(steady));
absolute.speed_mean_error_rpm = mean(abs(logs.speed_rpm(steady) - logs.omega_ref_rpm(steady)), 'omitnan');
absolute.switching_frequency_Hz = sw.average_leg_switching_frequency_Hz;
absolute.mean_total_eval_count = mean(logs.total_eval_count(steady), 'omitnan');
end

function pass = judge_case_local(absolute, case_name)
pass.eval = abs(absolute.mean_total_eval_count - 11) < 1e-9;
pass.switch = absolute.switching_frequency_Hz >= 8000 && absolute.switching_frequency_Hz <= 12000;
if contains(case_name, 'paper')
    speed_limit = 60;
    torque_limit = 4.0;
    current_limit = 12.0;
    speed_error_limit = 60;
else
    speed_limit = 12;
    torque_limit = 2.0;
    current_limit = 5.0;
    speed_error_limit = 8;
end
pass.stability = absolute.speed_pp_rpm <= speed_limit && ...
    absolute.torque_pp_Nm <= torque_limit && ...
    absolute.id_pp_A <= current_limit && ...
    absolute.iq_pp_A <= current_limit && ...
    absolute.speed_mean_error_rpm <= speed_error_limit;
pass.overall = pass.eval && pass.switch && pass.stability;
end

function value = peak_to_peak_local(x)
x = x(isfinite(x));
if isempty(x)
    value = NaN;
else
    value = max(x) - min(x);
end
end
