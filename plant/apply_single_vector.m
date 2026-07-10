function [state, applied] = apply_single_vector(state, command, motor, inverter, sim, load_torque)
%APPLY_SINGLE_VECTOR Apply a single inverter vector for one control period.
table = voltage_vector_table(inverter);
voltage_alpha_beta = table.alpha_beta(:, command.vector_index + 1);
remaining = sim.Ts_control;

while remaining > 0
    dt = min(sim.Ts_simulation, remaining);
    voltage_dq = park_transform(voltage_alpha_beta, state.theta_e);
    state = ipmsm_model(state, voltage_dq, load_torque, motor, dt);
    remaining = remaining - dt;
end

applied.mode = 'single';
applied.last_vector_index = command.vector_index;
applied.last_voltage_alpha_beta = voltage_alpha_beta;
applied.last_voltage_dq = park_transform(voltage_alpha_beta, state.theta_e);
applied.last_switching_state = table.switching_states(command.vector_index + 1, :);
end
