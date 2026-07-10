function T = run_paper_application_mode_check()
%RUN_PAPER_APPLICATION_MODE_CHECK Compare average vs piecewise dual-vector plant application.

initialize_paths();
motor = motor_params();
inverter = inverter_params();
control = control_params();
base_sim = simulation_params();

torque_constant = motor_torque_constant(motor);
control.current_limit = max(control.current_limit, 1.2 * 14.0 / torque_constant);
control.speed_integrator_limit = control.current_limit;

application_modes = {'average', 'piecewise'};
sequence_modes = {'v1_then_v2', 'v2_then_v1', 'v2_split', 'v1_split'};
rows = {};
idx = 0;

for a = 1:numel(application_modes)
for b = 1:numel(sequence_modes)
    sim = base_sim;
    sim.dual_application_mode = application_modes{a};
    sim.dual_sequence_mode = sequence_modes{b};
    if strcmpi(application_modes{a}, 'average') && b > 1
        continue;
    end

    fig = run_pair(motor, inverter, control, sim);
    idx = idx + 1;
    rows(idx, :) = {application_modes{a}, sequence_modes{b}, ...
        fig.raw_score, fig.plot50_score, ...
        fig.raw_speed_overshoot_rpm, fig.raw_id_negative_jitter_A, ...
        fig.raw_q_negative_overshoot_A, fig.raw_speed_drop_rpm, fig.raw_speed_rise_rpm, ...
        fig.plot50_speed_overshoot_rpm, fig.plot50_id_negative_jitter_A, ...
        fig.plot50_q_negative_overshoot_A, fig.plot50_speed_drop_rpm, ...
        fig.plot50_speed_rise_rpm, fig.mean_switching_frequency_Hz, fig.mean_eval_count}; %#ok<AGROW>
end
end

T = cell2table(rows, 'VariableNames', {'application_mode', 'sequence_mode', ...
    'raw_score', 'plot50_score', 'raw_Fig21_speed_overshoot_rpm', ...
    'raw_Fig21_id_negative_jitter_A', 'raw_Fig22_q_negative_overshoot_A', ...
    'raw_Fig22_speed_drop_rpm', 'raw_Fig22_speed_rise_rpm', ...
    'plot50_Fig21_speed_overshoot_rpm', 'plot50_Fig21_id_negative_jitter_A', ...
    'plot50_Fig22_q_negative_overshoot_A', 'plot50_Fig22_speed_drop_rpm', ...
    'plot50_Fig22_speed_rise_rpm', 'mean_switching_frequency_Hz', 'mean_eval_count'});
T = sortrows(T, 'raw_score');

out_dir = fullfile(base_sim.results_root, 'paper_figure_metrics');
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end
writetable(T, fullfile(out_dir, 'paper_application_mode_check.csv'));
disp(T);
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

raw21 = measure_speed_step(speed_result.logs, 0.2, inf);
raw22 = measure_load_pulse(load_result.logs, 0.2, 0.45, inf);
plot21 = measure_speed_step(speed_result.logs, 0.2, 50);
plot22 = measure_load_pulse(load_result.logs, 0.2, 0.45, 50);

fig.raw_speed_overshoot_rpm = raw21.speed_overshoot_rpm;
fig.raw_id_negative_jitter_A = raw21.id_negative_jitter_A;
fig.raw_q_negative_overshoot_A = raw22.q_negative_overshoot_A;
fig.raw_speed_drop_rpm = raw22.speed_drop_rpm;
fig.raw_speed_rise_rpm = raw22.speed_rise_rpm;
fig.raw_score = figure_score(raw21, raw22);

fig.plot50_speed_overshoot_rpm = plot21.speed_overshoot_rpm;
fig.plot50_id_negative_jitter_A = plot21.id_negative_jitter_A;
fig.plot50_q_negative_overshoot_A = plot22.q_negative_overshoot_A;
fig.plot50_speed_drop_rpm = plot22.speed_drop_rpm;
fig.plot50_speed_rise_rpm = plot22.speed_rise_rpm;
fig.plot50_score = figure_score(plot21, plot22);

fig.mean_switching_frequency_Hz = mean([raw21.switching_frequency_Hz, raw22.switching_frequency_Hz]);
fig.mean_eval_count = mean([raw21.mean_total_eval_count, raw22.mean_total_eval_count]);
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

function score = figure_score(fig21, fig22)
score = ...
    1.2 * abs(fig21.speed_overshoot_rpm - 0) + ...
    10.0 * abs(fig21.id_negative_jitter_A - (-0.76)) + ...
    10.0 * abs(fig22.q_negative_overshoot_A - 0.58) + ...
    0.03 * abs(fig22.speed_drop_rpm - 383) + ...
    0.03 * abs(fig22.speed_rise_rpm - 409) + ...
    0.002 * abs(mean([fig21.switching_frequency_Hz, fig22.switching_frequency_Hz]) - 10000);
end

function m = measure_speed_step(logs, step_time, cutoff_Hz)
t = logs.t;
speed_rpm = lowpass_or_raw(logs.speed_rpm, t, cutoff_Hz);
id = lowpass_or_raw(logs.id, t, cutoff_Hz);
post = t >= step_time & t <= step_time + 0.12;
late = t >= step_time + 0.05;
final_ref = max(logs.omega_ref_rpm);
m.speed_overshoot_rpm = max(max(speed_rpm(post)) - final_ref, 0);
m.id_negative_jitter_A = min(id(post));
m.mean_total_eval_count = mean(logs.total_eval_count(late), 'omitnan');
sw = calculate_switching_frequency(t(late), logs.switch_transition(late));
m.switching_frequency_Hz = sw.average_leg_switching_frequency_Hz;
end

function m = measure_load_pulse(logs, load_on_time, load_off_time, cutoff_Hz)
t = logs.t;
speed_rpm = lowpass_or_raw(logs.speed_rpm, t, cutoff_Hz);
iq = lowpass_or_raw(logs.iq, t, cutoff_Hz);
iq_ref = lowpass_or_raw(logs.iq_ref, t, cutoff_Hz);
on_window = t >= load_on_time & t <= load_off_time;
off_window = t >= load_off_time & t <= load_off_time + 0.18;
late = t >= load_on_time + 0.08;
ref = logs.omega_ref_rpm(find(on_window, 1));
off_iq_error = iq(off_window) - iq_ref(off_window);
m.q_negative_overshoot_A = abs(min(off_iq_error));
m.speed_drop_rpm = ref - min(speed_rpm(on_window));
m.speed_rise_rpm = max(speed_rpm(off_window)) - ref;
m.mean_total_eval_count = mean(logs.total_eval_count(late), 'omitnan');
sw = calculate_switching_frequency(t(late), logs.switch_transition(late));
m.switching_frequency_Hz = sw.average_leg_switching_frequency_Hz;
end

function y = lowpass_or_raw(x, t, cutoff_Hz)
if isinf(cutoff_Hz)
    y = x;
    return;
end
y = x;
tau = 1 / (2 * pi * cutoff_Hz);
for k = 2:numel(x)
    dt = t(k) - t(k - 1);
    alpha = dt / (tau + dt);
    y(k) = y(k - 1) + alpha * (x(k) - y(k - 1));
end
end
