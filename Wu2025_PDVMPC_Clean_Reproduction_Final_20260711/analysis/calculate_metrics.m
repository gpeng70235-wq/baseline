function metrics = calculate_metrics(result)
%CALCULATE_METRICS Compute comparison metrics for one simulation result.
logs = result.logs;
motor = result.motor;
sim = result.sim;
n = numel(logs.t);
start_idx = max(1, floor(n * sim.steady_state_fraction));
idx = start_idx:n;

id_error = logs.id(idx) - logs.id_ref(idx);
iq_error = logs.iq(idx) - logs.iq_ref(idx);

metrics.case_name = result.case.name;
metrics.controller = result.controller;
metrics.id_rmse_A = sqrt(mean(id_error.^2));
metrics.iq_rmse_A = sqrt(mean(iq_error.^2));
metrics.current_rmse_A = sqrt(mean(id_error.^2 + iq_error.^2));
fundamental_hz = abs(mean(logs.omega_m(idx))) * motor.pole_pairs / (2*pi);
[metrics.phase_current_thd_percent, thd_info] = calculate_thd(logs.ia(idx), sim.Ts_control, fundamental_hz);
metrics.phase_current_thd_status = thd_info.status;
metrics.phase_current_thd_method = thd_info.method;
metrics.phase_current_thd_cycles = thd_info.cycles;
metrics.phase_current_thd_harmonics_used = thd_info.harmonics_used;

torque_metrics = calculate_torque_ripple(logs.torque_e(idx));
metrics.torque_ripple_std_percent = torque_metrics.std_percent;
metrics.torque_ripple_peak_to_peak_Nm = torque_metrics.peak_to_peak_Nm;

switch_metrics = calculate_switching_frequency(logs.t(idx), logs.switch_transition(idx));
metrics.switch_transition_per_second = switch_metrics.transition_per_second;
metrics.average_leg_switching_frequency_Hz = switch_metrics.average_leg_switching_frequency_Hz;
metrics.paper_equivalent_switching_frequency_Hz = switch_metrics.paper_equivalent_switching_frequency_Hz;
metrics.mean_total_eval_count = mean_without_nan(logs.total_eval_count(idx));
metrics.mean_controller_time_s = mean_without_nan(logs.controller_time(idx));
metrics.max_controller_time_s = max(logs.controller_time(idx));
metrics.mean_speed_error_rpm = mean_without_nan(logs.speed_rpm(idx) - logs.omega_ref_rpm(idx));
metrics.max_abs_id_A = max(abs(logs.id));
metrics.max_abs_iq_A = max(abs(logs.iq));
metrics.max_abs_speed_rpm = max(abs(logs.speed_rpm));
metrics.max_abs_torque_Nm = max(abs(logs.torque_e));
end

function value = mean_without_nan(x)
x = x(:);
x = x(isfinite(x));
if isempty(x)
    value = NaN;
else
    value = mean(x);
end
end
