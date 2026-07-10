function report = run_torque_ripple_diagnostics()
%RUN_TORQUE_RIPPLE_DIAGNOSTICS Separate slow excursion from fast torque ripple.
initialize_paths();

sim = simulation_params();
cases = {'paper_steady_3000rpm_8Nm', ...
    'paper_speed_step_2500_to_3000rpm_8Nm', ...
    'paper_load_step_0_to_14Nm_3000rpm'};
controllers = {'c_dvmpc', 'wu2025'};

rows = {};
for c = 1:numel(cases)
    for k = 1:numel(controllers)
        filename = fullfile(sim.results_root, controllers{k}, cases{c}, 'timeseries.mat');
        if ~exist(filename, 'file')
            error('run_torque_ripple_diagnostics:MissingTimeseries', ...
                'Missing timeseries file: %s', filename);
        end
        data = load(filename, 'logs');
        logs = data.logs;
        rows(end + 1, :) = make_row(cases{c}, controllers{k}, logs, sim); %#ok<AGROW>
    end
end

report.metrics = cell2table(rows, 'VariableNames', {'case_name','controller', ...
    'torque_pp_half_Nm','torque_pp_last_100ms_Nm','torque_pp_last_50ms_Nm', ...
    'torque_fast_pp_20ms_detrend_Nm','torque_fast_pp_10ms_detrend_Nm', ...
    'iq_pp_half_A','iq_pp_last_50ms_A','iq_fast_pp_20ms_detrend_A', ...
    'speed_pp_half_rpm','speed_pp_last_50ms_rpm'});

out_dir = fullfile(sim.results_root, 'torque_ripple_diagnostics', 'tables');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end
writetable(report.metrics, fullfile(out_dir, 'torque_ripple_diagnostics.csv'));
end

function row = make_row(case_name, controller, logs, sim)
t = logs.t(:);
torque = logs.torque_e(:);
iq = logs.iq(:);
speed = logs.speed_rpm(:);

half_mask = t >= t(end) * sim.steady_state_fraction;
last_100ms = t >= t(end) - 0.1;
last_50ms = t >= t(end) - 0.05;

torque_fast_20 = detrended_pp(torque, sim.Ts_control, half_mask, 0.020);
torque_fast_10 = detrended_pp(torque, sim.Ts_control, half_mask, 0.010);
iq_fast_20 = detrended_pp(iq, sim.Ts_control, half_mask, 0.020);

row = {case_name, controller, pp(torque(half_mask)), pp(torque(last_100ms)), ...
    pp(torque(last_50ms)), torque_fast_20, torque_fast_10, pp(iq(half_mask)), ...
    pp(iq(last_50ms)), iq_fast_20, pp(speed(half_mask)), pp(speed(last_50ms))};
end

function value = pp(x)
x = x(isfinite(x));
if isempty(x)
    value = NaN;
else
    value = max(x) - min(x);
end
end

function value = detrended_pp(x, Ts, mask, window_s)
x = x(:);
mask = mask(:) & isfinite(x);
if ~any(mask)
    value = NaN;
    return;
end
window_n = max(3, round(window_s / Ts));
trend = movmean(x, window_n, 'omitnan');
residual = x - trend;
value = pp(residual(mask));
end
