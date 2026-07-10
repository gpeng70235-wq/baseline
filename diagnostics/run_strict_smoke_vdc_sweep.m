function sweep = run_strict_smoke_vdc_sweep()
%RUN_STRICT_SMOKE_VDC_SWEEP Sweep DC-link interpretation for strict smoke.
initialize_paths();
motor = motor_params();
base_inverter = inverter_params();
control = control_params();
sim = simulation_params();
cases = test_cases();
case_cfg = cases(strcmp({cases.name}, 'smoke'));

control.lambda = 0.5;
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

vdc_values = [20 30 40 50 60 70 80 90 100 120 140 160 180 200 220 240 260 280 300 320 340 360 380];
rows = {};
for k = 1:numel(vdc_values)
    inverter = base_inverter;
    inverter.Vdc = vdc_values(k);
    try
        result = simulate_case(case_cfg, 'wu2025', motor, inverter, control, sim);
        validate_full_simulation(result);
        a = strict_smoke_absolute_vdc(logs_from(result));
        score = strict_smoke_score_vdc(a);
        failed = '';
    catch err
        a = empty_absolute_vdc();
        score = inf;
        failed = err.identifier;
    end
    rows(k, :) = {vdc_values(k), score, a.speed_pp_rpm, a.id_pp_A, a.iq_pp_A, ...
        a.torque_pp_Nm, a.speed_mean_error_rpm, a.iq_mean_error_A, ...
        a.switching_frequency_Hz, a.mean_total_eval_count, failed}; %#ok<AGROW>
end

sweep = cell2table(rows, 'VariableNames', {'Vdc', 'score', 'speed_pp_rpm', ...
    'id_pp_A', 'iq_pp_A', 'torque_pp_Nm', 'speed_mean_error_rpm', ...
    'iq_mean_error_A', 'switching_frequency_Hz', 'mean_total_eval_count', 'failed'});
sweep = sortrows(sweep, 'score');

out_dir = fullfile(sim.results_root, 'strict_smoke');
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end
writetable(sweep, fullfile(out_dir, 'strict_smoke_vdc_sweep.csv'));
disp(sweep);
end

function logs = logs_from(result)
logs = result.logs;
end

function absolute = strict_smoke_absolute_vdc(logs)
steady = logs.t >= 0.5 * max(logs.t);
sw = calculate_switching_frequency(logs.t(steady), logs.switch_transition(steady));
absolute.speed_pp_rpm = peak_to_peak_vdc(logs.speed_rpm(steady));
absolute.id_pp_A = peak_to_peak_vdc(logs.id(steady));
absolute.iq_pp_A = peak_to_peak_vdc(logs.iq(steady));
absolute.torque_pp_Nm = peak_to_peak_vdc(logs.torque_e(steady));
absolute.speed_mean_error_rpm = mean(abs(logs.speed_rpm(steady) - logs.omega_ref_rpm(steady)), 'omitnan');
absolute.iq_mean_error_A = mean(abs(logs.iq(steady) - logs.iq_ref(steady)), 'omitnan');
absolute.switching_frequency_Hz = sw.average_leg_switching_frequency_Hz;
absolute.mean_total_eval_count = mean(logs.total_eval_count(steady), 'omitnan');
end

function score = strict_smoke_score_vdc(a)
score = ...
    3.0 * a.torque_pp_Nm + ...
    0.20 * a.id_pp_A + ...
    0.20 * a.iq_pp_A + ...
    0.05 * a.speed_pp_rpm + ...
    0.20 * a.speed_mean_error_rpm + ...
    0.50 * a.iq_mean_error_A + ...
    0.002 * abs(a.switching_frequency_Hz - 10000) + ...
    1000 * abs(a.mean_total_eval_count - 11);
end

function absolute = empty_absolute_vdc()
absolute.speed_pp_rpm = NaN;
absolute.id_pp_A = NaN;
absolute.iq_pp_A = NaN;
absolute.torque_pp_Nm = NaN;
absolute.speed_mean_error_rpm = NaN;
absolute.iq_mean_error_A = NaN;
absolute.switching_frequency_Hz = NaN;
absolute.mean_total_eval_count = NaN;
end

function value = peak_to_peak_vdc(x)
x = x(isfinite(x));
if isempty(x)
    value = NaN;
else
    value = max(x) - min(x);
end
end
