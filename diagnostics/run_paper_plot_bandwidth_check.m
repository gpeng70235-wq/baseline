function T = run_paper_plot_bandwidth_check()
%RUN_PAPER_PLOT_BANDWIDTH_CHECK Check whether plot/measurement bandwidth
%explains the Fig. 21/22 current-label gap.
%
% This diagnostic does not change the controller. It recomputes the paper
% figure metrics from an existing run after applying a first-order
% low-pass measurement/display model to speed and dq-current traces.

initialize_paths();
sim = simulation_params();
report_file = fullfile(sim.results_root, 'paper_figure_metrics', ...
    'paper_figure_metrics_report.mat');
if ~exist(report_file, 'file')
    report = run_paper_figure_metrics(); %#ok<NASGU>
end
loaded = load(report_file, 'report');
report = loaded.report;

fcs = [10 20 30 40 50 80 100 150 200 300 500 1000 inf];
rows = cell(numel(fcs), 8);

for k = 1:numel(fcs)
    fc = fcs(k);
    fig21 = measure_speed_step_filtered(report.speed_result.logs, 0.2, fc);
    fig22 = measure_load_pulse_filtered(report.load_result.logs, 0.2, 0.45, fc);
    mean_switching = mean([fig21.switching_frequency_Hz, fig22.switching_frequency_Hz]);
    score = ...
        1.2 * abs(fig21.speed_overshoot_rpm - 0) + ...
        10.0 * abs(fig21.id_negative_jitter_A - (-0.76)) + ...
        10.0 * abs(fig22.q_negative_overshoot_A - 0.58) + ...
        0.03 * abs(fig22.speed_drop_rpm - 383) + ...
        0.03 * abs(fig22.speed_rise_rpm - 409) + ...
        0.002 * abs(mean_switching - 10000);

    rows(k, :) = {fc, score, fig21.speed_overshoot_rpm, ...
        fig21.id_negative_jitter_A, fig22.q_negative_overshoot_A, ...
        fig22.speed_drop_rpm, fig22.speed_rise_rpm, mean_switching};
end

T = cell2table(rows, 'VariableNames', {'plot_filter_cutoff_Hz', 'score', ...
    'Fig21_speed_overshoot_rpm', 'Fig21_id_negative_jitter_A', ...
    'Fig22_q_negative_overshoot_A', 'Fig22_speed_drop_rpm', ...
    'Fig22_speed_rise_rpm', 'switching_frequency_Hz'});

out_dir = fullfile(sim.results_root, 'paper_figure_metrics');
writetable(T, fullfile(out_dir, 'paper_plot_bandwidth_check.csv'));
disp(T);
end

function m = measure_speed_step_filtered(logs, step_time, cutoff_Hz)
t = logs.t;
speed_rpm = lowpass_or_raw(logs.speed_rpm, t, cutoff_Hz);
id = lowpass_or_raw(logs.id, t, cutoff_Hz);
iq = lowpass_or_raw(logs.iq, t, cutoff_Hz);
iq_ref = lowpass_or_raw(logs.iq_ref, t, cutoff_Hz);

post = t >= step_time & t <= step_time + 0.12;
late = t >= step_time + 0.05;
final_ref = max(logs.omega_ref_rpm);

m.speed_overshoot_rpm = max(speed_rpm(post)) - final_ref;
m.speed_overshoot_rpm = max(m.speed_overshoot_rpm, 0);
m.id_negative_jitter_A = min(id(post));
m.iq_peak_error_A = max(abs(iq(post) - iq_ref(post)));
m.mean_total_eval_count = mean(logs.total_eval_count(late), 'omitnan');
sw = calculate_switching_frequency(t(late), logs.switch_transition(late));
m.switching_frequency_Hz = sw.average_leg_switching_frequency_Hz;
end

function m = measure_load_pulse_filtered(logs, load_on_time, load_off_time, cutoff_Hz)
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
m.iq_peak_error_A = max(abs([iq(on_window) - iq_ref(on_window); off_iq_error]));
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
