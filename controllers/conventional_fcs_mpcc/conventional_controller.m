function [command, diag] = conventional_controller(meas, refs, prev, motor, inverter, sim)
%CONVENTIONAL_CONTROLLER Single-vector FCS-MPCC baseline.
Ts = sim.Ts_control;
xk = [meas.id; meas.iq];
ref = [refs.id; refs.iq];
omega_e = meas.omega_e;

table = voltage_vector_table(inverter);
xk1 = predict_current(xk, prev.applied_voltage_dq, omega_e, motor, Ts);

costs = zeros(1, 8);
predicted_currents = zeros(2, 8);
voltages_dq = zeros(2, 8);

for idx = 1:8
    u_dq = park_transform(table.alpha_beta(:, idx), meas.theta_e);
    voltages_dq(:, idx) = u_dq;
    predicted_currents(:, idx) = predict_current(xk1, u_dq, omega_e, motor, Ts);
    costs(idx) = cost_function(ref, predicted_currents(:, idx));
end

[best_cost, best_idx] = min(costs);
vector_index = best_idx - 1;

command.type = 'single_vector';
command.vector_index = vector_index;
command.voltage_alpha_beta = table.alpha_beta(:, best_idx);
command.voltage_dq = voltages_dq(:, best_idx);
command.switching_state = table.switching_states(best_idx, :);
command.T1 = Ts;
command.T2 = 0;
command.d1 = 1;
command.d2 = 0;
command.V1_index = vector_index;
command.V2_index = NaN;

diag.controller = 'conventional';
diag.costs = costs;
diag.best_cost = best_cost;
diag.predicted_currents = predicted_currents;
diag.eval_count = 8;
diag.vector_index = vector_index;
diag.switch_transition = sum(abs(prev.second_switching_state - command.switching_state));
diag.first_stage_eval_count = 8;
diag.second_stage_eval_count = 0;
diag.total_eval_count = 8;
diag.first_stage_costs = costs;
diag.second_stage_costs = NaN(1, 3);
diag.total_cost = best_cost;
end
