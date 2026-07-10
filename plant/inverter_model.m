function out = inverter_model(vector_index, theta_e, inverter)
%INVERTER_MODEL Return switching state and voltage for a paper index u0..u7.
table = voltage_vector_table(inverter);
idx = vector_index + 1;
if idx < 1 || idx > 8 || idx ~= round(idx)
    error('inverter_model:IndexOutOfRange', 'Vector index must be an integer from 0 to 7.');
end
out.vector_index = vector_index;
out.switching_state = table.switching_states(idx, :);
out.voltage_alpha_beta = table.alpha_beta(:, idx);
out.voltage_dq = park_transform(out.voltage_alpha_beta, theta_e);
end
