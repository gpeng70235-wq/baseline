function [table_out, traces] = measure_fig23_current_step(motor, inverter, control, sim, write_output, controllers, test_speed_rpm, test_window)
%MEASURE_FIG23_CURRENT_STEP Reproduce the direct q-current step in Fig. 23.
initialize_paths();
if nargin < 1 || isempty(motor), motor = motor_params(); end
if nargin < 2 || isempty(inverter), inverter = inverter_params(); end
if nargin < 3 || isempty(control), control = control_params(); end
if nargin < 4 || isempty(sim), sim = simulation_params(); end
if nargin < 5 || isempty(write_output), write_output = true; end
if nargin < 6 || isempty(controllers), controllers = {'c_dvmpc', 'wu2025'}; end
if nargin < 7 || isempty(test_speed_rpm), test_speed_rpm = motor.rated_speed_rpm; end
if nargin < 8 || isempty(test_window)
    test_window.step_time = 0.020;
    test_window.t_end = 0.050;
end
assert(test_window.step_time > 0 && test_window.t_end > test_window.step_time, ...
    'measure_fig23_current_step:InvalidTestWindow');

rows = cell(numel(controllers), 13);
traces = cell(numel(controllers), 1);
for k = 1:numel(controllers)
    fprintf('Running Fig. 23 direct-current step / %s...\n', controllers{k});
    trace = simulate_current_step(controllers{k}, motor, inverter, control, ...
        sim, test_speed_rpm, test_window);
    traces{k} = trace;
    rows(k, :) = measure_trace(trace);
end

table_out = cell2table(rows, 'VariableNames', { ...
    'controller', 'test_speed_rpm', 'paper_transient_time_ms', ...
    'current_response_time_95_ms', 'current_rise_time_10_90_ms', ...
    'current_settling_time_5pct_ms', 'current_settling_time_2pct_ms', ...
    'peak_iq_A', 'overshoot_A', 'steady_mean_iq_A', ...
    'steady_iq_pp_A', 'mean_eval_count', 'plant_sample_time_s'});

if write_output
    out_dir = fullfile(sim.results_root, 'paper_gate');
    if ~exist(out_dir, 'dir'), mkdir(out_dir); end
    writetable(table_out, fullfile(out_dir, 'fig23_current_step_metrics.csv'));
    disp(table_out);
end
end

function trace = simulate_current_step(controller_name, motor, inverter, control, sim, test_speed_rpm, test_window)
Ts = sim.Ts_control;
dt = sim.Ts_simulation;
n_sub = round(Ts / dt);
if abs(n_sub * dt - Ts) > 100 * eps(Ts)
    error('measure_fig23_current_step:NonIntegerPlantRatio', ...
        'Ts_control/Ts_simulation must be an integer.');
end

step_time = test_window.step_time;
t_end = test_window.t_end;
n_control = floor(t_end / Ts) + 1;
n_plant = (n_control - 1) * n_sub;

state.id = 0;
state.iq = 0;
state.omega_m = test_speed_rpm * 2*pi / 60;
state.theta_m = 0;
state.theta_e = 0;
state.torque_e = motor_torque(state.id, state.iq, motor);
prev = initial_previous_state(state, control, Ts);

trace.controller = controller_name;
trace.test_speed_rpm = test_speed_rpm;
trace.step_time = step_time;
trace.t_end = t_end;
trace.initial_iq_ref = 0;
trace.final_iq_ref = 10;
trace.Ts_control = Ts;
trace.Ts_plant = dt;
trace.control_t = NaN(n_control, 1);
trace.control_iq = NaN(n_control, 1);
trace.control_iq_ref = NaN(n_control, 1);
trace.eval_count = NaN(n_control, 1);
trace.plant_t = NaN(n_plant, 1);
trace.plant_iq = NaN(n_plant, 1);
plant_row = 0;

for step = 1:n_control
    t0 = (step - 1) * Ts;
    prev.applied_voltage_dq = park_transform( ...
        prev.applied_voltage_alpha_beta, state.theta_e);
    refs.id = 0;
    if t0 < step_time
        refs.iq = trace.initial_iq_ref;
    else
        refs.iq = trace.final_iq_ref;
    end
    meas = make_measurement(state, motor);
    [command, diag] = evaluate_controller(controller_name, meas, refs, ...
        prev, motor, inverter, control, sim);

    trace.control_t(step) = t0;
    trace.control_iq(step) = state.iq;
    trace.control_iq_ref(step) = refs.iq;
    trace.eval_count(step) = diag.total_eval_count;

    if step < n_control
        [state, segment] = apply_fixed_speed_command( ...
            state, command, motor, inverter, sim, t0);
        idx = plant_row + (1:numel(segment.t));
        trace.plant_t(idx) = segment.t;
        trace.plant_iq(idx) = segment.iq;
        plant_row = plant_row + numel(segment.t);
    end

    prev.second_switching_state = command.switching_state;
    prev.applied_voltage_alpha_beta = command.voltage_alpha_beta;
    prev.vector_index = command.V2_index;
    prev.dual_command = command;
    if isfield(diag, 'first') && isfield(diag.first, 'predicted_current_V1')
        prev.predicted_current = diag.first.predicted_current_V1;
        prev.predicted_current_two_step = prev.predicted_current_first_vector;
        prev.predicted_current_first_vector = diag.first.predicted_current_V1;
        prev.predicted_current_one_step = diag.first.delay_compensated_current;
    end
end
end

function row = measure_trace(trace)
n_average = round(trace.Ts_control / trace.Ts_plant);
iq_average = movmean(trace.plant_iq, [n_average - 1, 0], 'omitnan');
post = trace.plant_t >= trace.step_time;
late = trace.plant_t >= trace.step_time + 0.020;
target = trace.final_iq_ref;
initial = trace.initial_iq_ref;

response_95 = first_reach_time(trace.plant_t, iq_average, ...
    trace.step_time, initial, target, 0.95);
t10 = first_reach_time(trace.plant_t, iq_average, ...
    trace.step_time, initial, target, 0.10);
t90 = first_reach_time(trace.plant_t, iq_average, ...
    trace.step_time, initial, target, 0.90);
settling_5 = settling_time(trace.plant_t, iq_average, ...
    trace.step_time, target, 0.05 * abs(target - initial));
settling_2 = settling_time(trace.plant_t, iq_average, ...
    trace.step_time, target, 0.02 * abs(target - initial));

if strcmpi(trace.controller, 'c_dvmpc')
    paper_time = 5.0;
else
    paper_time = 3.7;
end
row = {trace.controller, trace.test_speed_rpm, paper_time, response_95, t90 - t10, ...
    settling_5, settling_2, max(trace.plant_iq(post)), ...
    max(trace.plant_iq(post)) - target, mean(iq_average(late)), ...
    peak_to_peak(iq_average(late)), ...
    mean(trace.eval_count(trace.control_t >= trace.step_time)), ...
    trace.Ts_plant};
end

function elapsed_ms = first_reach_time(t, y, step_time, initial, target, fraction)
threshold = initial + fraction * (target - initial);
post = find(t >= step_time);
if target >= initial
    local = find(y(post) >= threshold, 1, 'first');
else
    local = find(y(post) <= threshold, 1, 'first');
end
if isempty(local)
    elapsed_ms = NaN;
else
    elapsed_ms = 1000 * (t(post(local)) - step_time);
end
end

function elapsed_ms = settling_time(t, y, step_time, target, tolerance)
post = find(t >= step_time);
outside = find(abs(y(post) - target) > tolerance);
if isempty(outside)
    elapsed_ms = 0;
elseif outside(end) >= numel(post)
    elapsed_ms = NaN;
else
    elapsed_ms = 1000 * (t(post(outside(end) + 1)) - step_time);
end
end

function [command, diag] = evaluate_controller(name, meas, refs, prev, motor, inverter, control, sim)
switch lower(name)
    case 'c_dvmpc'
        [command, diag] = c_dvmpc_controller( ...
            meas, refs, prev, motor, inverter, control, sim);
    case 'wu2025'
        [command, diag] = wu2025_controller( ...
            meas, refs, prev, motor, inverter, control, sim);
    otherwise
        error('measure_fig23_current_step:UnknownController', ...
            'Unknown controller %s.', name);
end
end

function meas = make_measurement(state, motor)
meas.id = state.id;
meas.iq = state.iq;
meas.omega_m = state.omega_m;
meas.omega_e = motor.pole_pairs * state.omega_m;
meas.theta_e = state.theta_e;
meas.torque_e = state.torque_e;
end

function prev = initial_previous_state(state, control, Ts)
prev.second_switching_state = control.initial_previous_switching_state;
prev.applied_voltage_alpha_beta = [0; 0];
prev.applied_voltage_dq = control.initial_previous_voltage_dq;
prev.vector_index = control.initial_previous_vector_index;
prev.predicted_current = [state.id; state.iq];
prev.predicted_current_first_vector = [state.id; state.iq];
prev.predicted_current_two_step = [state.id; state.iq];
prev.predicted_current_one_step = [state.id; state.iq];
prev.dual_command = initial_command(control.initial_previous_vector_index, Ts);
end

function [state, segment] = apply_fixed_speed_command(state, command, motor, inverter, sim, t0)
table = voltage_vector_table(inverter);
if strcmpi(sim.dual_application_mode, 'average')
    voltages = command.voltage_alpha_beta;
    durations = sim.Ts_control;
else
    v1 = table.alpha_beta(:, command.V1_index + 1);
    v2 = table.alpha_beta(:, command.V2_index + 1);
    switch lower(sim.dual_sequence_mode)
        case 'v1_then_v2'
            voltages = [v1, v2];
            durations = [command.T1, command.T2];
        case 'v2_then_v1'
            voltages = [v2, v1];
            durations = [command.T2, command.T1];
        case 'v1_split'
            voltages = [v1, v2, v1];
            durations = [0.5 * command.T1, command.T2, 0.5 * command.T1];
        case 'v2_split'
            voltages = [v2, v1, v2];
            durations = [0.5 * command.T2, command.T1, 0.5 * command.T2];
        otherwise
            error('measure_fig23_current_step:UnsupportedSequence', ...
                'Unsupported Fig. 23 pulse sequence %s.', sim.dual_sequence_mode);
    end
end
positive = durations > 10 * eps(sim.Ts_control);
durations = durations(positive);
voltages = voltages(:, positive);
boundaries = cumsum(durations);

n_sub = round(sim.Ts_control / sim.Ts_simulation);
segment.t = NaN(n_sub, 1);
segment.iq = NaN(n_sub, 1);
elapsed = 0;
segment_index = 1;
for row = 1:n_sub
    interval_end = row * sim.Ts_simulation;
    while elapsed < interval_end - 10 * eps(sim.Ts_control)
        while segment_index < numel(boundaries) && ...
                elapsed >= boundaries(segment_index) - 10 * eps(sim.Ts_control)
            segment_index = segment_index + 1;
        end
        sub_end = min(interval_end, boundaries(segment_index));
        state = apply_fixed_speed_voltage(state, voltages(:, segment_index), ...
            sub_end - elapsed, motor);
        elapsed = sub_end;
    end
    segment.t(row) = t0 + elapsed;
    segment.iq(row) = state.iq;
end
end

function state = apply_fixed_speed_voltage(state, voltage_alpha_beta, duration, motor)
if duration <= 0, return; end
omega_e = motor.pole_pairs * state.omega_m;
voltage_dq = park_transform(voltage_alpha_beta, state.theta_e);
did = (-motor.Rs / motor.Ld) * state.id + ...
    omega_e * motor.Lq / motor.Ld * state.iq + voltage_dq(1) / motor.Ld;
diq = -omega_e * motor.Ld / motor.Lq * state.id - ...
    (motor.Rs / motor.Lq) * state.iq + voltage_dq(2) / motor.Lq - ...
    omega_e * motor.psi_f / motor.Lq;
state.id = state.id + duration * did;
state.iq = state.iq + duration * diq;
state.theta_e = mod(state.theta_e + duration * omega_e, 2*pi);
state.theta_m = mod(state.theta_e / motor.pole_pairs, 2*pi);
state.torque_e = motor_torque(state.id, state.iq, motor);
end

function command = initial_command(vector_index, Ts)
table = voltage_vector_table(inverter_params());
command.type = 'dual_vector';
command.V1_index = vector_index;
command.V2_index = vector_index;
command.vector_index = vector_index;
command.T1 = Ts;
command.T2 = 0;
command.d1 = 1;
command.d2 = 0;
command.V1_voltage_alpha_beta = table.alpha_beta(:, vector_index + 1);
command.V2_voltage_alpha_beta = table.alpha_beta(:, vector_index + 1);
command.voltage_alpha_beta = table.alpha_beta(:, vector_index + 1);
command.switching_state = table.switching_states(vector_index + 1, :);
end

function value = peak_to_peak(x)
x = x(isfinite(x));
value = max(x) - min(x);
end
