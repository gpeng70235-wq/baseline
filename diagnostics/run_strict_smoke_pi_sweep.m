function sweep = run_strict_smoke_pi_sweep()
%RUN_STRICT_SMOKE_PI_SWEEP Sweep unspecified speed PI gains for smoke.
initialize_paths();
motor = motor_params();
base_inverter = inverter_params();
base_control = control_params();
sim = simulation_params();
cases = test_cases();
case_cfg = cases(strcmp({cases.name}, 'smoke'));

vdc_values = 40:1:55;
kp_values = [0.6 0.8 1.0 1.2 1.5 2.0];
ki_values = [120 160 200 240 260 280 320 380];

rows = {};
idx = 0;
for a = 1:numel(vdc_values)
for b = 1:numel(kp_values)
for c = 1:numel(ki_values)
    inverter = base_inverter;
    inverter.Vdc = vdc_values(a);
    control = base_control;
    control.lambda = 0.5;
    control.speed_kp = kp_values(b);
    control.speed_ki = ki_values(c);
    control.wu_delay_compensation_mode = 'ignored';
    control.wu_prediction_error_mode = 'v1_minus_sample';
    control.wu_first_selection_mode = 'total_cost';
    control.wu_second_error_model = 'delta_voltage_no_c';
    control.wu_duration_g1_mode = 'tracking_cost';
    control.wu_duration_formula_mode = 'inverse_cost';
    control.prediction_voltage_angle_mode = 'one_step_ahead';
    sim.dual_sequence_mode = 'v1_then_v2';
    sim.previous_dual_voltage_mode = 'last_vector';
    sim.dual_application_mode = 'piecewise';

    try
        result = simulate_case(case_cfg, 'wu2025', motor, inverter, control, sim);
        validate_full_simulation(result);
        a_abs = strict_smoke_absolute_pi(result.logs);
        score = strict_smoke_score_pi(a_abs);
        failed = '';
    catch err
        a_abs = empty_absolute_pi();
        score = inf;
        failed = err.identifier;
    end

    idx = idx + 1;
    rows(idx, :) = {idx, vdc_values(a), kp_values(b), ki_values(c), score, ...
        a_abs.speed_pp_rpm, a_abs.id_pp_A, a_abs.iq_pp_A, a_abs.torque_pp_Nm, ...
        a_abs.speed_mean_error_rpm, a_abs.iq_mean_error_A, ...
        a_abs.switching_frequency_Hz, a_abs.mean_total_eval_count, failed}; %#ok<AGROW>
end
end
end

sweep = cell2table(rows, 'VariableNames', {'idx', 'Vdc', 'speed_kp', 'speed_ki', ...
    'score', 'speed_pp_rpm', 'id_pp_A', 'iq_pp_A', 'torque_pp_Nm', ...
    'speed_mean_error_rpm', 'iq_mean_error_A', 'switching_frequency_Hz', ...
    'mean_total_eval_count', 'failed'});
sweep = sortrows(sweep, 'score');

out_dir = fullfile(sim.results_root, 'strict_smoke');
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end
writetable(sweep, fullfile(out_dir, 'strict_smoke_pi_sweep.csv'));
disp(sweep(1:min(20, height(sweep)), :));
end

function absolute = strict_smoke_absolute_pi(logs)
steady = logs.t >= 0.5 * max(logs.t);
sw = calculate_switching_frequency(logs.t(steady), logs.switch_transition(steady));
absolute.speed_pp_rpm = peak_to_peak_pi(logs.speed_rpm(steady));
absolute.id_pp_A = peak_to_peak_pi(logs.id(steady));
absolute.iq_pp_A = peak_to_peak_pi(logs.iq(steady));
absolute.torque_pp_Nm = peak_to_peak_pi(logs.torque_e(steady));
absolute.speed_mean_error_rpm = mean(abs(logs.speed_rpm(steady) - logs.omega_ref_rpm(steady)), 'omitnan');
absolute.iq_mean_error_A = mean(abs(logs.iq(steady) - logs.iq_ref(steady)), 'omitnan');
absolute.switching_frequency_Hz = sw.average_leg_switching_frequency_Hz;
absolute.mean_total_eval_count = mean(logs.total_eval_count(steady), 'omitnan');
end

function score = strict_smoke_score_pi(a)
score = ...
    3.0 * a.torque_pp_Nm + ...
    0.20 * a.id_pp_A + ...
    0.20 * a.iq_pp_A + ...
    0.05 * a.speed_pp_rpm + ...
    0.35 * a.speed_mean_error_rpm + ...
    0.50 * a.iq_mean_error_A + ...
    0.002 * abs(a.switching_frequency_Hz - 10000) + ...
    1000 * abs(a.mean_total_eval_count - 11);
end

function absolute = empty_absolute_pi()
absolute.speed_pp_rpm = NaN;
absolute.id_pp_A = NaN;
absolute.iq_pp_A = NaN;
absolute.torque_pp_Nm = NaN;
absolute.speed_mean_error_rpm = NaN;
absolute.iq_mean_error_A = NaN;
absolute.switching_frequency_Hz = NaN;
absolute.mean_total_eval_count = NaN;
end

function value = peak_to_peak_pi(x)
x = x(isfinite(x));
if isempty(x)
    value = NaN;
else
    value = max(x) - min(x);
end
end
