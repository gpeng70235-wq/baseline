function [state, applied] = apply_dual_vector(state, command, motor, inverter, sim, load_torque, previous_command)
%APPLY_DUAL_VECTOR Apply V1/V2 to the plant for one control period.
if nargin < 7
    previous_command = [];
end
if isfield(sim, 'dual_timing_mode')
    timing_mode = sim.dual_timing_mode;
else
    timing_mode = 'sample_to_sample';
end

if strcmpi(timing_mode, 'midpoint_pwm')
    if isempty(previous_command)
        error('apply_dual_vector:MissingPreviousCommand', ...
            'midpoint_pwm timing requires the previous PWM command.');
    end
    [state, applied] = apply_midpoint_interval(state, previous_command, command, ...
        motor, inverter, sim, load_torque);
    return;
end
if ~strcmpi(timing_mode, 'sample_to_sample')
    error('apply_dual_vector:UnknownTimingMode', ...
        'Unknown dual timing mode %s.', timing_mode);
end

mode = sim.dual_application_mode;
if strcmpi(mode, 'average')
    table = voltage_vector_table(inverter);
    v1 = table.alpha_beta(:, command.V1_index + 1);
    v2 = table.alpha_beta(:, command.V2_index + 1);
    v_eq = command.d1 * v1 + command.d2 * v2;
    state = apply_voltage_for_duration(state, v_eq, sim.Ts_control, motor, sim, load_torque);
    applied.mode = 'average';
    applied.last_voltage_alpha_beta = v_eq;
    applied.last_vector_index = command.V2_index;
else
    sequence = dual_vector_sequence(command, sim);
    for k = 1:size(sequence, 1)
        state = apply_vector_for_duration(state, sequence(k, 1), sequence(k, 2), ...
            motor, inverter, sim, load_torque);
    end
    table = voltage_vector_table(inverter);
    applied.mode = 'piecewise';
    applied.last_vector_index = sequence(end, 1);
    applied.last_voltage_alpha_beta = table.alpha_beta(:, applied.last_vector_index + 1);
end

applied.last_voltage_dq = park_transform(applied.last_voltage_alpha_beta, state.theta_e);
applied.last_switching_state = switching_state_table();
applied.last_switching_state = applied.last_switching_state(applied.last_vector_index + 1, :);
end

function [state, applied] = apply_midpoint_interval(state, previous_command, command, motor, inverter, sim, load_torque)
if ~strcmpi(sim.dual_application_mode, 'piecewise')
    error('apply_dual_vector:MidpointRequiresPiecewise', ...
        'midpoint_pwm timing requires piecewise vector application.');
end
if ~strcmpi(sim.dual_sequence_mode, 'v1_then_v2')
    error('apply_dual_vector:MidpointSequenceUnsupported', ...
        'midpoint_pwm currently implements the paper V1-then-V2 sequence only.');
end

half_period = 0.5 * sim.Ts_control;
tail = command_window(previous_command, half_period, sim.Ts_control, sim.Ts_control);
head = command_window(command, 0, half_period, sim.Ts_control);
sequence = [tail; head];
sequence = merge_adjacent_vectors(sequence);

for k = 1:size(sequence, 1)
    state = apply_vector_for_duration(state, sequence(k, 1), sequence(k, 2), ...
        motor, inverter, sim, load_torque);
end

if isempty(sequence)
    error('apply_dual_vector:EmptyMidpointSequence', ...
        'Midpoint PWM interval produced no positive-duration segment.');
end
table = voltage_vector_table(inverter);
applied.mode = 'midpoint_piecewise';
applied.last_vector_index = sequence(end, 1);
applied.last_voltage_alpha_beta = table.alpha_beta(:, applied.last_vector_index + 1);
applied.interval_duration = sum(sequence(:, 2));
if abs(applied.interval_duration - sim.Ts_control) > sim.duration_tolerance
    error('apply_dual_vector:MidpointDurationMismatch', ...
        'Midpoint PWM interval duration does not equal Ts.');
end
applied.last_voltage_dq = park_transform(applied.last_voltage_alpha_beta, state.theta_e);
states = switching_state_table();
applied.last_switching_state = states(applied.last_vector_index + 1, :);
end

function sequence = command_window(command, window_start, window_end, Ts)
T1 = min(max(command.T1, 0), Ts);
intervals = [command.V1_index, 0, T1; command.V2_index, T1, Ts];
sequence = zeros(0, 2);
for k = 1:size(intervals, 1)
    duration = max(0, min(window_end, intervals(k, 3)) - max(window_start, intervals(k, 2)));
    if duration > 0
        sequence(end + 1, :) = [intervals(k, 1), duration]; %#ok<AGROW>
    end
end
end

function merged = merge_adjacent_vectors(sequence)
merged = zeros(0, 2);
for k = 1:size(sequence, 1)
    if ~isempty(merged) && merged(end, 1) == sequence(k, 1)
        merged(end, 2) = merged(end, 2) + sequence(k, 2);
    else
        merged(end + 1, :) = sequence(k, :); %#ok<AGROW>
    end
end
end

function sequence = dual_vector_sequence(command, sim)
if isfield(sim, 'dual_sequence_mode')
    mode = sim.dual_sequence_mode;
else
    mode = 'v1_then_v2';
end

switch lower(mode)
    case 'v1_then_v2'
        sequence = [command.V1_index, command.T1; command.V2_index, command.T2];
    case 'v2_then_v1'
        sequence = [command.V2_index, command.T2; command.V1_index, command.T1];
    case 'v2_split'
        sequence = [command.V2_index, 0.5 * command.T2; ...
            command.V1_index, command.T1; ...
            command.V2_index, 0.5 * command.T2];
    case 'v1_split'
        sequence = [command.V1_index, 0.5 * command.T1; ...
            command.V2_index, command.T2; ...
            command.V1_index, 0.5 * command.T1];
    otherwise
        error('apply_dual_vector:UnknownDualSequenceMode', ...
            'Unknown dual sequence mode %s.', mode);
end
sequence = sequence(sequence(:, 2) > 0, :);
end

function state = apply_vector_for_duration(state, vector_index, duration, motor, inverter, sim, load_torque)
table = voltage_vector_table(inverter);
voltage_alpha_beta = table.alpha_beta(:, vector_index + 1);
state = apply_voltage_for_duration(state, voltage_alpha_beta, duration, motor, sim, load_torque);
end

function state = apply_voltage_for_duration(state, voltage_alpha_beta, duration, motor, sim, load_torque)
remaining = duration;
while remaining > 0
    dt = min(sim.Ts_simulation, remaining);
    voltage_dq = park_transform(voltage_alpha_beta, state.theta_e);
    state = ipmsm_model(state, voltage_dq, load_torque, motor, dt);
    remaining = remaining - dt;
end
end
