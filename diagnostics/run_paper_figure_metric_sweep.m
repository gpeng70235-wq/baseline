function sweep = run_paper_figure_metric_sweep()
%RUN_PAPER_FIGURE_METRIC_SWEEP Optimize directly against Fig. 21/22 labels.
initialize_paths();
motor = motor_params();
base_inverter = inverter_params();
base_control = control_params();
base_sim = simulation_params();

vdc_values = [160 180];
kp_values = [0.25 0.4 0.6 0.8];
ki_values = [30 60 90 120];
g2_scales = [8 12];

rows = {};
idx = 0;
for a = 1:numel(vdc_values)
for b = 1:numel(kp_values)
for c = 1:numel(ki_values)
for d = 1:numel(g2_scales)
    inverter = base_inverter;
    inverter.Vdc = vdc_values(a);
    control = base_control;
    control.lambda = 0.5;
    control.speed_kp = kp_values(b);
    control.speed_ki = ki_values(c);
    control.wu_first_selection_mode = 'total_cost';
    control.wu_delay_compensation_mode = 'ignored';
    control.wu_prediction_error_mode = 'v1_minus_sample';
    control.wu_second_error_model = 'delta_voltage_with_c';
    control.wu_duration_g1_mode = 'total_cost';
    control.wu_duration_formula_mode = 'inverse_cost';
    control.wu_duration_g2_scale = g2_scales(d);
    control.prediction_voltage_angle_mode = 'one_step_ahead';
    sim = base_sim;
    sim.dual_application_mode = 'average';
    sim.dual_sequence_mode = 'v1_then_v2';
    sim.previous_dual_voltage_mode = 'last_vector';

    torque_constant = motor_torque_constant(motor);
    control.current_limit = max(control.current_limit, 1.2 * 14.0 / torque_constant);
    control.speed_integrator_limit = control.current_limit;

    try
        fig = run_pair(motor, inverter, control, sim);
        failed = '';
    catch err
        fig = empty_fig_metrics();
        failed = err.identifier;
    end
    idx = idx + 1;
    rows(idx, :) = {idx, vdc_values(a), kp_values(b), ki_values(c), g2_scales(d), ...
        fig.score, fig.speed_overshoot_rpm, fig.id_negative_jitter_A, ...
        fig.q_negative_overshoot_A, fig.speed_drop_rpm, fig.speed_rise_rpm, ...
        fig.mean_switching_frequency_Hz, fig.mean_eval_count, failed}; %#ok<AGROW>
end
end
end
end

sweep = cell2table(rows, 'VariableNames', {'idx', 'Vdc', 'speed_kp', 'speed_ki', ...
    'g2_scale', 'score', 'Fig21_speed_overshoot_rpm', 'Fig21_id_negative_jitter_A', ...
    'Fig22_q_negative_overshoot_A', 'Fig22_speed_drop_rpm', 'Fig22_speed_rise_rpm', ...
    'mean_switching_frequency_Hz', 'mean_eval_count', 'failed'});
sweep = sortrows(sweep, 'score');

out_dir = fullfile(base_sim.results_root, 'paper_figure_metrics');
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end
writetable(sweep, fullfile(out_dir, 'paper_figure_metric_sweep.csv'));
disp(sweep(1:min(25, height(sweep)), :));
end

function fig = run_pair(motor, inverter, control, sim)
speed_case = make_case('fig21_speed_step_2500_to_3000rpm_8Nm', ...
    0.5, 2500, 3000, 0.2, 8.0, 8.0, inf);
load_case = make_load_pulse_case('fig22_load_pulse_0_14_0Nm_3000rpm', ...
    0.8, 3000, [0.0 0.2 0.45], [0.0 14.0 0.0]);

speed_result = simulate_case(speed_case, 'wu2025', motor, inverter, control, sim);
validate_full_simulation(speed_result);
load_result = simulate_case(load_case, 'wu2025', motor, inverter, control, sim);
validate_full_simulation(load_result);

fig21 = measure_speed_step(speed_result.logs, speed_case.speed_profile.step_time);
fig22 = measure_load_pulse(load_result.logs, load_case.load_profile.times(2), load_case.load_profile.times(3));
fig.speed_overshoot_rpm = fig21.speed_overshoot_rpm;
fig.id_negative_jitter_A = fig21.id_negative_jitter_A;
fig.q_negative_overshoot_A = fig22.q_negative_overshoot_A;
fig.speed_drop_rpm = fig22.speed_drop_rpm;
fig.speed_rise_rpm = fig22.speed_rise_rpm;
fig.mean_switching_frequency_Hz = mean([fig21.switching_frequency_Hz, fig22.switching_frequency_Hz]);
fig.mean_eval_count = mean([fig21.mean_total_eval_count, fig22.mean_total_eval_count]);
fig.score = figure_score(fig);
end

function score = figure_score(fig)
score = ...
    1.2 * abs(fig.speed_overshoot_rpm - 0) + ...
    10.0 * abs(fig.id_negative_jitter_A - (-0.76)) + ...
    10.0 * abs(fig.q_negative_overshoot_A - 0.58) + ...
    0.03 * abs(fig.speed_drop_rpm - 383) + ...
    0.03 * abs(fig.speed_rise_rpm - 409) + ...
    0.002 * abs(fig.mean_switching_frequency_Hz - 10000) + ...
    1000 * abs(fig.mean_eval_count - 11);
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

function c = make_load_pulse_case(name, t_end, speed_rpm, load_times, load_values)
motor = motor_params();
c.name = name;
c.t_end = t_end;
c.id_ref = 0;
c.initial_speed_rpm = speed_rpm;
c.initial_id = 0;
c.initial_iq = torque_to_iq(load_values(1), motor);
c.speed_profile.initial_rpm = speed_rpm;
c.speed_profile.final_rpm = speed_rpm;
c.speed_profile.step_time = inf;
c.load_profile.initial_torque = load_values(1);
c.load_profile.final_torque = load_values(end);
c.load_profile.step_time = load_times(2);
c.load_profile.times = load_times;
c.load_profile.values = load_values;
end

function m = measure_speed_step(logs, step_time)
post = logs.t >= step_time & logs.t <= step_time + 0.12;
late = logs.t >= step_time + 0.05;
final_ref = max(logs.omega_ref_rpm);
m.speed_overshoot_rpm = max(logs.speed_rpm(post)) - final_ref;
m.speed_overshoot_rpm = max(m.speed_overshoot_rpm, 0);
m.id_negative_jitter_A = min(logs.id(post));
m.mean_total_eval_count = mean(logs.total_eval_count(late), 'omitnan');
sw = calculate_switching_frequency(logs.t(late), logs.switch_transition(late));
m.switching_frequency_Hz = sw.average_leg_switching_frequency_Hz;
end

function m = measure_load_pulse(logs, load_on_time, load_off_time)
on_window = logs.t >= load_on_time & logs.t <= load_off_time;
off_window = logs.t >= load_off_time & logs.t <= load_off_time + 0.18;
late = logs.t >= load_on_time + 0.08;
ref = logs.omega_ref_rpm(find(on_window, 1));
off_iq_error = logs.iq(off_window) - logs.iq_ref(off_window);
m.q_negative_overshoot_A = abs(min(off_iq_error));
m.speed_drop_rpm = ref - min(logs.speed_rpm(on_window));
m.speed_rise_rpm = max(logs.speed_rpm(off_window)) - ref;
m.mean_total_eval_count = mean(logs.total_eval_count(late), 'omitnan');
sw = calculate_switching_frequency(logs.t(late), logs.switch_transition(late));
m.switching_frequency_Hz = sw.average_leg_switching_frequency_Hz;
end

function fig = empty_fig_metrics()
fig.speed_overshoot_rpm = NaN;
fig.id_negative_jitter_A = NaN;
fig.q_negative_overshoot_A = NaN;
fig.speed_drop_rpm = NaN;
fig.speed_rise_rpm = NaN;
fig.mean_switching_frequency_Hz = NaN;
fig.mean_eval_count = NaN;
fig.score = inf;
end
