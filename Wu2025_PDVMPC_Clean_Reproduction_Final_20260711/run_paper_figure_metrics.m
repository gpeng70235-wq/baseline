function report = run_paper_figure_metrics()
%RUN_PAPER_FIGURE_METRICS Compute metrics that match Wu paper figure labels.
initialize_paths();
motor = motor_params();
inverter = inverter_params();
control = control_params();
sim = simulation_params();

speed_case = make_case('fig21_speed_step_2500_to_3000rpm_8Nm', ...
    0.5, 2500, 3000, 0.2, 8.0, 8.0, inf);
load_case = make_load_pulse_case('fig22_load_pulse_0_14_0Nm_3000rpm', ...
    0.8, 3000, [0.0 0.2 0.45], [0.0 14.0 0.0]);

fprintf('Running figure metric case %s / wu2025...\n', speed_case.name);
speed_control = control_for_case(control, speed_case, motor);
speed_result = simulate_case(speed_case, 'wu2025', motor, inverter, speed_control, sim);
validate_full_simulation(speed_result);
speed_metrics = calculate_metrics(speed_result);
save_case_results(speed_result, speed_metrics);

fprintf('Running figure metric case %s / wu2025...\n', load_case.name);
load_control = control_for_case(control, load_case, motor);
load_result = simulate_case(load_case, 'wu2025', motor, inverter, load_control, sim);
validate_full_simulation(load_result);
load_metrics = calculate_metrics(load_result);
save_case_results(load_result, load_metrics);

fig21 = measure_speed_step(speed_result.logs, speed_case.speed_profile.step_time);
fig22 = measure_load_pulse(load_result.logs, load_case.load_profile.times(2), load_case.load_profile.times(3));
plot_cutoff_Hz = sim.paper_plot_current_cutoff_Hz;
fig21_plot = measure_speed_step(speed_result.logs, speed_case.speed_profile.step_time, plot_cutoff_Hz);
fig22_plot = measure_load_pulse(load_result.logs, load_case.load_profile.times(2), load_case.load_profile.times(3), plot_cutoff_Hz);
fig21_scope = measure_speed_step_scope(speed_result.logs, speed_case.speed_profile.step_time);
fig22_scope = measure_load_pulse_scope(load_result.logs, load_case.load_profile.times(2), load_case.load_profile.times(3));

rows = {
    'Fig21_speed_overshoot_rpm', 0, fig21.speed_overshoot_rpm, fig21.speed_overshoot_rpm - 0, 'P-DVMPC label: 0 rpm overshoot';
    'Fig21_id_negative_jitter_A', -0.76, fig21.id_negative_jitter_A, fig21.id_negative_jitter_A - (-0.76), 'P-DVMPC label: -0.76 A';
    'Fig21_id_negative_jitter_A_display', -0.76, fig21_plot.id_negative_jitter_A, fig21_plot.id_negative_jitter_A - (-0.76), 'Same trace with configured first-order paper-plot measurement/display bandwidth';
    'Fig21_id_negative_jitter_A_scope', -0.76, fig21_scope.id_negative_jitter_A, fig21_scope.id_negative_jitter_A - (-0.76), 'Logged scope/measured current channel from simulation_params.paper_plot_current_cutoff_Hz';
    'Fig21_iq_peak_error_A', NaN, fig21.iq_peak_error_A, NaN, 'Paper figure does not give exact value';
    'Fig22_q_negative_overshoot_A', 0.58, fig22.q_negative_overshoot_A, fig22.q_negative_overshoot_A - 0.58, 'P-DVMPC label near 0.58 A';
    'Fig22_q_negative_overshoot_A_display', 0.58, fig22_plot.q_negative_overshoot_A, fig22_plot.q_negative_overshoot_A - 0.58, 'Same trace with configured first-order paper-plot measurement/display bandwidth';
    'Fig22_q_negative_overshoot_A_scope', 0.58, fig22_scope.q_negative_overshoot_A, fig22_scope.q_negative_overshoot_A - 0.58, 'Logged scope/measured current channel from simulation_params.paper_plot_current_cutoff_Hz';
    'Fig22_speed_drop_rpm', 3000 - 2617, fig22.speed_drop_rpm, fig22.speed_drop_rpm - (3000 - 2617), 'P-DVMPC figure min speed about 2617 rpm';
    'Fig22_speed_rise_rpm', 3409 - 3000, fig22.speed_rise_rpm, fig22.speed_rise_rpm - (3409 - 3000), 'P-DVMPC figure max speed about 3409 rpm';
    'Mean_eval_count', 11, mean([fig21.mean_total_eval_count, fig22.mean_total_eval_count]), ...
        mean([fig21.mean_total_eval_count, fig22.mean_total_eval_count]) - 11, 'P-DVMPC 8+3 evaluations';
    'Mean_switching_frequency_Hz', 10000, mean([fig21.switching_frequency_Hz, fig22.switching_frequency_Hz]), ...
        mean([fig21.switching_frequency_Hz, fig22.switching_frequency_Hz]) - 10000, 'Wu Fig. 15 commutation-pair definition';
    'Mean_average_leg_switching_frequency_Hz', NaN, mean([fig21.average_leg_switching_frequency_Hz, fig22.average_leg_switching_frequency_Hz]), ...
        NaN, 'Engineering per-leg transition rate; not compared to the paper 10 kHz label'
};

report.table = cell2table(rows, 'VariableNames', ...
    {'metric', 'paper_target', 'current_value', 'current_minus_paper', 'source_note'});
report.fig21 = fig21;
report.fig22 = fig22;
report.fig21_display = fig21_plot;
report.fig22_display = fig22_plot;
report.fig21_scope = fig21_scope;
report.fig22_scope = fig22_scope;
report.speed_result = speed_result;
report.load_result = load_result;

out_dir = fullfile(sim.results_root, 'paper_figure_metrics');
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end
writetable(report.table, fullfile(out_dir, 'paper_vs_current_figure_metrics.csv'));
save(fullfile(out_dir, 'paper_figure_metrics_report.mat'), 'report');
disp(report.table);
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

function m = measure_speed_step(logs, step_time, cutoff_Hz)
if nargin < 3
    cutoff_Hz = inf;
end
t = logs.t;
speed_rpm = lowpass_or_raw(logs.speed_rpm, t, cutoff_Hz);
id = lowpass_or_raw(logs.id, t, cutoff_Hz);
iq = lowpass_or_raw(logs.iq, t, cutoff_Hz);
iq_ref = lowpass_or_raw(logs.iq_ref, t, cutoff_Hz);
post = logs.t >= step_time;
late = logs.t >= step_time + 0.05;
final_ref = max(logs.omega_ref_rpm);
m.speed_overshoot_rpm = max(speed_rpm(post)) - final_ref;
m.speed_overshoot_rpm = max(m.speed_overshoot_rpm, 0);
m.id_negative_jitter_A = min(id(post));
m.iq_peak_error_A = max(abs(iq(post) - iq_ref(post)));
m.speed_settling_mean_error_rpm = mean(abs(logs.speed_rpm(late) - logs.omega_ref_rpm(late)), 'omitnan');
m.mean_total_eval_count = mean(logs.total_eval_count(late), 'omitnan');
sw = calculate_switching_frequency(logs.t(late), logs.switch_transition(late));
m.switching_frequency_Hz = sw.paper_equivalent_switching_frequency_Hz;
m.average_leg_switching_frequency_Hz = sw.average_leg_switching_frequency_Hz;
end

function m = measure_load_pulse(logs, load_on_time, load_off_time, cutoff_Hz)
if nargin < 4
    cutoff_Hz = inf;
end
t = logs.t;
speed_rpm = lowpass_or_raw(logs.speed_rpm, t, cutoff_Hz);
iq = lowpass_or_raw(logs.iq, t, cutoff_Hz);
iq_ref = lowpass_or_raw(logs.iq_ref, t, cutoff_Hz);
on_window = logs.t >= load_on_time & logs.t <= load_off_time;
off_window = logs.t >= load_off_time & logs.t <= load_off_time + 0.18;
late = logs.t >= load_on_time + 0.08;
ref = logs.omega_ref_rpm(find(on_window, 1));
off_iq_error = iq(off_window) - iq_ref(off_window);
m.q_negative_overshoot_A = max(0, -min(iq(off_window)));
m.speed_drop_rpm = ref - min(speed_rpm(on_window));
m.speed_rise_rpm = max(speed_rpm(off_window)) - ref;
m.iq_peak_error_A = max(abs([iq(on_window) - iq_ref(on_window); off_iq_error]));
m.speed_settling_mean_error_rpm = mean(abs(logs.speed_rpm(late) - logs.omega_ref_rpm(late)), 'omitnan');
m.mean_total_eval_count = mean(logs.total_eval_count(late), 'omitnan');
sw = calculate_switching_frequency(logs.t(late), logs.switch_transition(late));
m.switching_frequency_Hz = sw.paper_equivalent_switching_frequency_Hz;
m.average_leg_switching_frequency_Hz = sw.average_leg_switching_frequency_Hz;
end

function m = measure_speed_step_scope(logs, step_time)
if ~isfield(logs, 'id_scope')
    m = measure_speed_step(logs, step_time, 50);
    return;
end
t = logs.t;
post = t >= step_time;
late = t >= step_time + 0.05;
final_ref = max(logs.omega_ref_rpm);
m.speed_overshoot_rpm = max(logs.speed_rpm(post)) - final_ref;
m.speed_overshoot_rpm = max(m.speed_overshoot_rpm, 0);
m.id_negative_jitter_A = min(logs.id_scope(post));
m.iq_peak_error_A = max(abs(logs.iq_scope(post) - logs.iq_ref(post)));
m.speed_settling_mean_error_rpm = mean(abs(logs.speed_rpm(late) - logs.omega_ref_rpm(late)), 'omitnan');
m.mean_total_eval_count = mean(logs.total_eval_count(late), 'omitnan');
sw = calculate_switching_frequency(t(late), logs.switch_transition(late));
m.switching_frequency_Hz = sw.paper_equivalent_switching_frequency_Hz;
m.average_leg_switching_frequency_Hz = sw.average_leg_switching_frequency_Hz;
end

function m = measure_load_pulse_scope(logs, load_on_time, load_off_time)
if ~isfield(logs, 'iq_scope')
    m = measure_load_pulse(logs, load_on_time, load_off_time, 50);
    return;
end
t = logs.t;
on_window = t >= load_on_time & t <= load_off_time;
off_window = t >= load_off_time & t <= load_off_time + 0.18;
late = t >= load_on_time + 0.08;
ref = logs.omega_ref_rpm(find(on_window, 1));
off_iq_error = logs.iq_scope(off_window) - logs.iq_ref(off_window);
m.q_negative_overshoot_A = max(0, -min(logs.iq_scope(off_window)));
m.speed_drop_rpm = ref - min(logs.speed_rpm(on_window));
m.speed_rise_rpm = max(logs.speed_rpm(off_window)) - ref;
m.iq_peak_error_A = max(abs([logs.iq_scope(on_window) - logs.iq_ref(on_window); off_iq_error]));
m.speed_settling_mean_error_rpm = mean(abs(logs.speed_rpm(late) - logs.omega_ref_rpm(late)), 'omitnan');
m.mean_total_eval_count = mean(logs.total_eval_count(late), 'omitnan');
sw = calculate_switching_frequency(t(late), logs.switch_transition(late));
m.switching_frequency_Hz = sw.paper_equivalent_switching_frequency_Hz;
m.average_leg_switching_frequency_Hz = sw.average_leg_switching_frequency_Hz;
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
