function [state, applied] = apply_dual_vector(state, command, motor, inverter, sim, load_torque)
%APPLY_DUAL_VECTOR Apply V1/V2 to the plant for one control period.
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
