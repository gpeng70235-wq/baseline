function table_out = measure_fig23_paper_profile(profile, write_output)
%MEASURE_FIG23_PAPER_PROFILE Measure Table IV from one common scope channel.
initialize_paths();
if nargin < 1 || isempty(profile)
    profiles = paper_section_profiles();
    profile = profiles.fig23;
end
if nargin < 2 || isempty(write_output), write_output = true; end

controllers = {'c_dvmpc', 'wu2025'};
[raw, traces] = measure_fig23_current_step(profile.motor, ...
    profile.inverter, profile.control, profile.sim, false, controllers, ...
    profile.test_speed_rpm, profile.test_window);
rows = cell(numel(controllers), 16);

for index = 1:numel(controllers)
    measured = measure_channel(traces{index}, ...
        profile.measurement_cutoff_Hz);
    raw_row = raw(strcmpi(raw.controller, controllers{index}), :);
    if strcmpi(controllers{index}, 'c_dvmpc')
        paper_time_ms = 5.0;
    else
        paper_time_ms = 3.7;
    end
    rows(index, :) = {controllers{index}, profile.test_speed_rpm, ...
        profile.inverter.Vdc, profile.measurement_cutoff_Hz, ...
        paper_time_ms, measured.rise_10_90_ms, ...
        measured.response_95_ms, measured.pre_mean_A, ...
        measured.pre_pp_A, measured.steady_mean_A, ...
        measured.steady_pp_A, measured.peak_A, ...
        raw_row.steady_mean_iq_A, raw_row.steady_iq_pp_A, ...
        raw_row.mean_eval_count, raw_row.plant_sample_time_s};
end

table_out = cell2table(rows, 'VariableNames', { ...
    'controller', 'test_speed_rpm', 'Vdc_V', ...
    'measurement_cutoff_Hz', 'paper_transient_time_ms', ...
    'current_rise_time_10_90_ms', 'current_response_time_95_ms', ...
    'pre_step_mean_iq_A', 'pre_step_iq_pp_A', ...
    'steady_mean_iq_A', 'steady_iq_pp_A', 'peak_iq_A', ...
    'raw_steady_mean_iq_A', 'raw_steady_iq_pp_A', ...
    'mean_eval_count', 'plant_sample_time_s'});

if write_output
    out_dir = fullfile(profile.sim.results_root, 'paper_gate');
    if ~exist(out_dir, 'dir'), mkdir(out_dir); end
    writetable(table_out, fullfile(out_dir, ...
        'fig23_paper_profile_metrics.csv'));
    disp(table_out);
end
end

function metric = measure_channel(trace, cutoff_Hz)
iq = lowpass_trace(trace.plant_iq, trace.plant_t, cutoff_Hz);
t10 = first_reach_time(trace.plant_t, iq, trace.step_time, ...
    trace.initial_iq_ref, trace.final_iq_ref, 0.10);
t90 = first_reach_time(trace.plant_t, iq, trace.step_time, ...
    trace.initial_iq_ref, trace.final_iq_ref, 0.90);
metric.rise_10_90_ms = t90 - t10;
metric.response_95_ms = first_reach_time(trace.plant_t, iq, ...
    trace.step_time, trace.initial_iq_ref, trace.final_iq_ref, 0.95);
pre = trace.plant_t >= trace.step_time - 0.05 & ...
    trace.plant_t < trace.step_time;
late = trace.plant_t >= trace.step_time + 0.02;
post = trace.plant_t >= trace.step_time;
metric.pre_mean_A = mean(iq(pre));
metric.pre_pp_A = max(iq(pre)) - min(iq(pre));
metric.steady_mean_A = mean(iq(late));
metric.steady_pp_A = max(iq(late)) - min(iq(late));
metric.peak_A = max(iq(post));
end

function y = lowpass_trace(x, t, cutoff_Hz)
y = x;
tau = 1 / (2 * pi * cutoff_Hz);
for index = 2:numel(x)
    dt = t(index) - t(index - 1);
    alpha = dt / (tau + dt);
    y(index) = y(index - 1) + alpha * (x(index) - y(index - 1));
end
end

function elapsed_ms = first_reach_time(t, y, step_time, initial, target, fraction)
threshold = initial + fraction * (target - initial);
post = find(t >= step_time);
local = find(y(post) >= threshold, 1, 'first');
if isempty(local)
    elapsed_ms = NaN;
else
    elapsed_ms = 1000 * (t(post(local)) - step_time);
end
end
