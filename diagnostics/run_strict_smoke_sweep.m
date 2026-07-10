function sweep = run_strict_smoke_sweep()
%RUN_STRICT_SMOKE_SWEEP Sweep paper-interpretation options for Wu smoke.
initialize_paths();
motor = motor_params();
inverter = inverter_params();
base_control = control_params();
base_sim = simulation_params();
cases = test_cases();
case_cfg = cases(strcmp({cases.name}, 'smoke'));

delay_modes = {'ignored', 'one_step'};
error_models = {'affine_c', 'no_affine_c', 'delta_voltage_no_c', 'delta_voltage_with_c'};
duration_g1_modes = {'tracking_cost', 'total_cost'};
duration_formula_modes = {'inverse_cost', 'direct_cost'};
angle_modes = {'current', 'one_step_ahead'};
sequence_modes = {'v1_then_v2', 'v2_then_v1', 'v1_split', 'v2_split'};
previous_voltage_modes = {'last_vector', 'equivalent'};
application_modes = {'piecewise', 'average'};

rows = {};
idx = 0;
for a = 1:numel(delay_modes)
for b = 1:numel(error_models)
for c = 1:numel(duration_g1_modes)
for d = 1:numel(duration_formula_modes)
for e = 1:numel(angle_modes)
for f = 1:numel(sequence_modes)
for g = 1:numel(previous_voltage_modes)
for h = 1:numel(application_modes)
    control = base_control;
    sim = base_sim;
    control.lambda = 0.5;
    control.wu_delay_compensation_mode = delay_modes{a};
    control.wu_prediction_error_mode = 'v1_minus_sample';
    control.wu_first_selection_mode = 'total_cost';
    control.wu_second_error_model = error_models{b};
    control.wu_duration_g1_mode = duration_g1_modes{c};
    control.wu_duration_formula_mode = duration_formula_modes{d};
    control.prediction_voltage_angle_mode = angle_modes{e};
    sim.dual_sequence_mode = sequence_modes{f};
    sim.previous_dual_voltage_mode = previous_voltage_modes{g};
    sim.dual_application_mode = application_modes{h};

    try
        result = simulate_case(case_cfg, 'wu2025', motor, inverter, control, sim);
        validate_full_simulation(result);
        absolute = strict_smoke_absolute(result.logs);
        score = strict_smoke_score(absolute);
        failed = '';
    catch err
        absolute = empty_absolute();
        score = inf;
        failed = err.identifier;
    end

    idx = idx + 1;
    rows(idx, :) = {idx, delay_modes{a}, error_models{b}, duration_g1_modes{c}, ...
        duration_formula_modes{d}, angle_modes{e}, sequence_modes{f}, ...
        previous_voltage_modes{g}, application_modes{h}, score, absolute.speed_pp_rpm, absolute.id_pp_A, ...
        absolute.iq_pp_A, absolute.torque_pp_Nm, absolute.speed_mean_error_rpm, ...
        absolute.iq_mean_error_A, absolute.switching_frequency_Hz, ...
        absolute.mean_total_eval_count, failed}; %#ok<AGROW>
end
end
end
end
end
end
end
end

sweep = cell2table(rows, 'VariableNames', {'idx', 'delay_mode', 'error_model', ...
    'duration_g1_mode', 'duration_formula_mode', 'angle_mode', 'sequence_mode', ...
    'previous_voltage_mode', 'application_mode', 'score', 'speed_pp_rpm', 'id_pp_A', 'iq_pp_A', ...
    'torque_pp_Nm', 'speed_mean_error_rpm', 'iq_mean_error_A', ...
    'switching_frequency_Hz', 'mean_total_eval_count', 'failed'});
sweep = sortrows(sweep, 'score');

out_dir = fullfile(base_sim.results_root, 'strict_smoke');
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end
writetable(sweep, fullfile(out_dir, 'strict_smoke_sweep.csv'));
disp(sweep(1:min(12, height(sweep)), :));
end

function absolute = strict_smoke_absolute(logs)
steady = logs.t >= 0.5 * max(logs.t);
sw = calculate_switching_frequency(logs.t(steady), logs.switch_transition(steady));
absolute.speed_pp_rpm = peak_to_peak(logs.speed_rpm(steady));
absolute.id_pp_A = peak_to_peak(logs.id(steady));
absolute.iq_pp_A = peak_to_peak(logs.iq(steady));
absolute.torque_pp_Nm = peak_to_peak(logs.torque_e(steady));
absolute.speed_mean_error_rpm = mean(abs(logs.speed_rpm(steady) - logs.omega_ref_rpm(steady)), 'omitnan');
absolute.iq_mean_error_A = mean(abs(logs.iq(steady) - logs.iq_ref(steady)), 'omitnan');
absolute.switching_frequency_Hz = sw.average_leg_switching_frequency_Hz;
absolute.mean_total_eval_count = mean(logs.total_eval_count(steady), 'omitnan');
end

function score = strict_smoke_score(a)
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

function absolute = empty_absolute()
absolute.speed_pp_rpm = NaN;
absolute.id_pp_A = NaN;
absolute.iq_pp_A = NaN;
absolute.torque_pp_Nm = NaN;
absolute.speed_mean_error_rpm = NaN;
absolute.iq_mean_error_A = NaN;
absolute.switching_frequency_Hz = NaN;
absolute.mean_total_eval_count = NaN;
end

function value = peak_to_peak(x)
x = x(isfinite(x));
if isempty(x)
    value = NaN;
else
    value = max(x) - min(x);
end
end
