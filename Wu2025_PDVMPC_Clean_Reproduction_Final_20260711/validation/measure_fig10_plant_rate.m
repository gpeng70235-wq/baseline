function table_out = measure_fig10_plant_rate(motor, inverter, control, sim, write_output, controllers)
%MEASURE_FIG10_PLANT_RATE Measure Fig. 10 current THD without sample aliasing.
initialize_paths();
if nargin < 1 || isempty(motor), motor = motor_params(); end
if nargin < 2 || isempty(inverter), inverter = inverter_params(); end
if nargin < 3 || isempty(control), control = control_params(); end
if nargin < 4 || isempty(sim), sim = simulation_params(); end
if nargin < 5 || isempty(write_output), write_output = true; end
if nargin < 6 || isempty(controllers), controllers = {'c_dvmpc', 'wu2025'}; end

rows = cell(numel(controllers), 16);
for k = 1:numel(controllers)
    fprintf('Running Fig. 10 plant-rate reconstruction / %s...\n', controllers{k});
    trace = simulate_fig10_case(controllers{k}, motor, inverter, control, sim);
    rows(k, :) = measure_trace(trace, motor);
end

table_out = cell2table(rows, 'VariableNames', { ...
    'controller', 'paper_thd_percent', 'control_sample_thd_percent', ...
    'plant_rate_thd_percent', 'plant_rate_thd_status', ...
    'mean_phase_current_A', 'phase_current_peak_A', ...
    'control_id_pp_A', 'control_iq_pp_A', 'plant_id_pp_A', ...
    'plant_iq_pp_A', 'plant_torque_pp_Nm', 'speed_pp_rpm', ...
    'paper_switching_frequency_Hz', 'mean_eval_count', ...
    'plant_sample_time_s'});

if write_output
    out_dir = fullfile(sim.results_root, 'paper_gate');
    if ~exist(out_dir, 'dir'), mkdir(out_dir); end
    writetable(table_out, fullfile(out_dir, 'fig10_plant_rate_metrics.csv'));
    disp(table_out);
end
end

function trace = simulate_fig10_case(controller_name, motor, inverter, control, sim)
case_cfg = make_case(motor);
control = control_for_case(control, case_cfg, motor);

Ts = sim.Ts_control;
dt = sim.Ts_simulation;
n_sub = round(Ts / dt);
if abs(n_sub * dt - Ts) > 100 * eps(Ts)
    error('measure_fig10_plant_rate:NonIntegerPlantRatio', ...
        'Ts_control/Ts_simulation must be an integer.');
end
n_control = floor(case_cfg.t_end / Ts) + 1;
n_plant = (n_control - 1) * n_sub;

state.id = case_cfg.initial_id;
state.iq = case_cfg.initial_iq;
state.omega_m = case_cfg.initial_speed_rpm * 2*pi / 60;
state.theta_m = 0;
state.theta_e = 0;
state.torque_e = motor_torque(state.id, state.iq, motor);

pi_state.integrator = case_cfg.load_profile.initial_torque / ...
    motor_torque_constant(motor);
pi_state.integrator = min(max(pi_state.integrator, ...
    -control.current_limit), control.current_limit);
prev = initial_previous_state(state, control, Ts);

trace.controller = controller_name;
trace.Ts_control = Ts;
trace.Ts_plant = dt;
trace.control_t = NaN(n_control, 1);
trace.control_id = NaN(n_control, 1);
trace.control_iq = NaN(n_control, 1);
trace.control_ia = NaN(n_control, 1);
trace.control_speed_rpm = NaN(n_control, 1);
trace.switch_transition = NaN(n_control, 1);
trace.eval_count = NaN(n_control, 1);
trace.plant_t = NaN(n_plant, 1);
trace.plant_id = NaN(n_plant, 1);
trace.plant_iq = NaN(n_plant, 1);
trace.plant_ia = NaN(n_plant, 1);
trace.plant_torque = NaN(n_plant, 1);
trace.plant_speed_rpm = NaN(n_plant, 1);
plant_row = 0;

for step = 1:n_control
    t0 = (step - 1) * Ts;
    prev.applied_voltage_dq = park_transform( ...
        prev.applied_voltage_alpha_beta, state.theta_e);
    [omega_ref, ~, load_torque] = reference_at_time(case_cfg, t0);
    [iq_ref, pi_state] = speed_pi_step( ...
        omega_ref, state.omega_m, pi_state, control, Ts);

    refs.id = case_cfg.id_ref;
    refs.iq = iq_ref;
    meas = make_measurement(state, motor);
    [command, diag] = evaluate_controller(controller_name, meas, refs, ...
        prev, motor, inverter, control, sim);

    trace.control_t(step) = t0;
    trace.control_id(step) = state.id;
    trace.control_iq(step) = state.iq;
    trace.control_ia(step) = phase_a(state);
    trace.control_speed_rpm(step) = state.omega_m * 60 / (2*pi);
    trace.switch_transition(step) = diag.switch_transition;
    trace.eval_count(step) = diag.total_eval_count;

    if step < n_control
        [state, segment] = apply_command_at_plant_rate( ...
            state, command, motor, inverter, sim, load_torque, t0);
        idx = plant_row + (1:numel(segment.t));
        trace.plant_t(idx) = segment.t;
        trace.plant_id(idx) = segment.id;
        trace.plant_iq(idx) = segment.iq;
        trace.plant_ia(idx) = segment.ia;
        trace.plant_torque(idx) = segment.torque;
        trace.plant_speed_rpm(idx) = segment.speed_rpm;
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

function row = measure_trace(trace, motor)
control_mask = trace.control_t >= 0.25;
plant_mask = trace.plant_t >= 0.25;
fundamental_hz = abs(mean(trace.plant_speed_rpm(plant_mask))) * ...
    motor.pole_pairs / 60;
[control_thd, ~] = calculate_thd(trace.control_ia(control_mask), ...
    trace.Ts_control, fundamental_hz);
[plant_thd, thd_info] = calculate_thd(trace.plant_ia(plant_mask), ...
    trace.Ts_plant, fundamental_hz);
switching = calculate_switching_frequency( ...
    trace.control_t(control_mask), trace.switch_transition(control_mask));

if strcmpi(trace.controller, 'c_dvmpc')
    paper_thd = 2.75;
else
    paper_thd = 2.48;
end
row = {trace.controller, paper_thd, control_thd, plant_thd, ...
    thd_info.status, mean(trace.plant_ia(plant_mask)), ...
    max(abs(trace.plant_ia(plant_mask))), ...
    peak_to_peak(trace.control_id(control_mask)), ...
    peak_to_peak(trace.control_iq(control_mask)), ...
    peak_to_peak(trace.plant_id(plant_mask)), ...
    peak_to_peak(trace.plant_iq(plant_mask)), ...
    peak_to_peak(trace.plant_torque(plant_mask)), ...
    peak_to_peak(trace.plant_speed_rpm(plant_mask)), ...
    switching.paper_equivalent_switching_frequency_Hz, ...
    mean(trace.eval_count(control_mask)), trace.Ts_plant};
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
        error('measure_fig10_plant_rate:UnknownController', ...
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

function [state, segment] = apply_command_at_plant_rate(state, command, motor, inverter, sim, load_torque, t0)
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
            error('measure_fig10_plant_rate:UnsupportedSequence', ...
                'Unsupported plant-rate pulse sequence %s.', sim.dual_sequence_mode);
    end
end
positive = durations > 10 * eps(sim.Ts_control);
durations = durations(positive);
voltages = voltages(:, positive);
boundaries = cumsum(durations);

n_sub = round(sim.Ts_control / sim.Ts_simulation);
segment.t = NaN(n_sub, 1);
segment.id = NaN(n_sub, 1);
segment.iq = NaN(n_sub, 1);
segment.ia = NaN(n_sub, 1);
segment.torque = NaN(n_sub, 1);
segment.speed_rpm = NaN(n_sub, 1);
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
        state = apply_voltage(state, voltages(:, segment_index), ...
            sub_end - elapsed, motor, load_torque);
        elapsed = sub_end;
    end
    segment.t(row) = t0 + elapsed;
    segment.id(row) = state.id;
    segment.iq(row) = state.iq;
    segment.ia(row) = phase_a(state);
    segment.torque(row) = state.torque_e;
    segment.speed_rpm(row) = state.omega_m * 60 / (2*pi);
end
if abs(elapsed - sim.Ts_control) > sim.duration_tolerance
    error('measure_fig10_plant_rate:DurationMismatch', ...
        'Applied segment duration does not equal one control period.');
end

function state = apply_voltage(state, voltage_alpha_beta, duration, motor, load_torque)
if duration <= 0, return; end
voltage_dq = park_transform(voltage_alpha_beta, state.theta_e);
state = ipmsm_model(state, voltage_dq, load_torque, motor, duration);
end
end

function ia = phase_a(state)
abc = inverse_clarke_transform( ...
    inverse_park_transform([state.id; state.iq], state.theta_e));
ia = abc(1);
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

function c = make_case(motor)
c.name = 'fig10_steady_3000rpm_8Nm';
c.t_end = 0.5;
c.id_ref = 0;
c.initial_speed_rpm = 3000;
c.initial_id = 0;
c.initial_iq = torque_to_iq(8, motor);
c.speed_profile.initial_rpm = 3000;
c.speed_profile.final_rpm = 3000;
c.speed_profile.step_time = inf;
c.load_profile.initial_torque = 8;
c.load_profile.final_torque = 8;
c.load_profile.step_time = inf;
end

function value = peak_to_peak(x)
x = x(isfinite(x));
value = max(x) - min(x);
end
